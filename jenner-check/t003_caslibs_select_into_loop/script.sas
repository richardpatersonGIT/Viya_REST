/* Adapted from Export_ImportCaslibs.sas (richardpatersonGIT/Viya_REST),
   macros %exportCaslibs and %importCaslibs.

   Both original macros are structured as: PROC HTTP GET against a live
   Viya casManagement endpoint -> libname json over the response ->
   PROC SQL "select ... into :caslib1-" building a macro-variable list
   of matching caslib names -> a %do i=1 %to &sqlobs loop that issues
   one more PROC HTTP call per caslib. The HTTP calls need a real Viya
   server and OAuth token and can't run standalone, but the
   select-into-macro-var-list-then-loop idiom that drives which caslibs
   get processed is the author's own logic and is exercised here
   verbatim against a mock "caslibs" table shaped like the real
   casManagement/servers/cas-shared-default/caslibs JSON response
   (name, description, "scope"). */

options obs=100;

/* mock of what libname resp json; resp.items would contain after
   GET &server/casManagement/servers/cas-shared-default/caslibs --
   same columns (name, description) the original PROC SQL step reads */
data work.items;
	length name $32 description $60;
	input name $ description $;
	datalines;
CASUSER Personal_caslib
Public Public_caslib
ocs_temp3 Temp_caslib_for_export
ocs_temp4 Another_temp_caslib
;
run;

/* ---- from %exportCaslibs: select the caslib(s) to export ---- */
proc sql;
 create table out_caslibs as
 select * from work.items
 where name='ocs_temp3';

 select strip(name) as name into :caslib1-
 from work.items
 where name='ocs_temp3';
quit;

%put NOTE: sqlobs=&sqlobs caslib1=&caslib1;

%macro exportCaslibsFromList;
	%do i=1 %to &sqlobs;
		%put NOTE: would GET casManagement/servers/cas-shared-default/caslibs/&&caslib&i and write it to &&caslib&i...json;
	%end;
%mend exportCaslibsFromList;

%exportCaslibsFromList;

/* ---- from %importCaslibs: select the caslib(s) to (re)import,
   honoring the same optional %if %bquote(&filter) NE %then where
   &filter; construct as the original ---- */
%macro selectCaslibsToImport(filter=);
	proc sql;
    	select strip(name) into :icaslib1-
    	from work.items
    	%if %bquote(&filter) NE %then where &filter;;
    quit;

    %put NOTE: import sqlobs=&sqlobs;
    %do i=1 %to &sqlobs;
    	%put NOTE: would DELETE then POST casManagement/servers/cas-shared-default/caslibs/&&icaslib&i;
    %end;
%mend selectCaslibsToImport;

%selectCaslibsToImport(filter=%str(name='ocs_temp3'));

proc print data=out_caslibs;
	title "caslib(s) selected for export";
run;
