/* Adapted from Export_Groups.sas (richardpatersonGIT/Viya_REST), macro
   %exportGroups.

   The original macro calls PROC HTTP against a live SAS Viya
   /identities/groups endpoint, reads the JSON response through the
   JSON libname engine, filters to providerid='local' with PROC SQL,
   then hand-writes a CLI-ready export JSON file with a DATA _NULL_
   step. The PROC HTTP round trip needs a real Viya server and OAuth
   token, so it can't run standalone -- everything downstream of the
   HTTP response is the author's code verbatim, substituting a small
   mock "response.items" table (shaped like the real /identities/groups
   payload: id, name, providerid) for the live HTTP JSON response. */

options obs=100;

/* mock of what libname response json; response.items would contain
   after GET &server/identities/groups?limit=10000 -- same column
   shape (id, name, providerid) the original PROC SQL step reads */
data work.items;
	length id $40 name $60 providerid $10;
	input id $ name $ providerid $;
	datalines;
grp001 SASAdministrators local
grp002 EsriUsers local
grp003 DataBuilders local
grp004 ApplicationAdministrators local
grp005 SASScoreUsers ldap
grp006 Content_creators local
grp007 All_Windows_RO ldap
grp008 EInvoice local
grp009 All_Windows ldap
grp010 Change_Password local
;
run;

%macro exportGroupsFromTable(itemstable=, exportfile=);

  libname out (work);
  proc sql;
     create table out.groups as
     select * from &itemstable
     where providerid='local';
  quit;

  filename export "&exportfile";
  data _null_;
    file export;
    set out.groups end=end;
    if _n_=1 then do;
    put '{';
    put '"Version":1,';
    put '"name":"&packagename",';
    put '"description":"&packagedescription",';
    put '"items":[';
    end;
    put '"/identities/groups/' id +(-1) '"';
    if not end then put ',';
    if end then do;
    put ']';
    put '}';
    end;
 run;

%mend exportGroupsFromTable;

%exportGroupsFromTable(itemstable=work.items, exportfile=./exportgroups.json);

data _null_;
	infile "./exportgroups.json";
	input;
	put _infile_;
run;
