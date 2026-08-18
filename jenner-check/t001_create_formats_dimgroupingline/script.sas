/* Adapted from Create_formats.sas (richardpatersonGIT/Viya_REST).
   Source used unmodified: the %sortkey macro (lines ~187-216) and the
   %loop macro (lines ~218-232), plus the "Create Format" DATA step +
   PROC FORMAT CNTLIN pattern repeated for each of the 12 groups
   (only the first 3 groups are reproduced here for a compact bundle;
   the pattern is identical for groups 4-12 in the original file).

   Substitutions made so this runs standalone:
     - DimGroupingLine_prod/_acc originally read from external LIBNAMEs
       MACPRD/MACOACC (a private SAS 9.4 metadata server). Replaced with
       a small inline DATALINES table shaped like the real source: a
       DimGroupingNumber key plus 12 pairs of (sortingN, GroupingN)
       columns, matching what %sortkey and %loop expect.
     - PROC FORMAT LIBRARY=APFMTLIB (an external format catalog path)
       changed to LIBRARY=WORK so the format catalog lands in WORK.
   Everything else -- the %sortkey encoding logic, the %loop macro, the
   DATA _EG_CFMT / PROC FORMAT CNTLIN / PROC SQL DROP TABLE sequence --
   is the author's code verbatim. */

options mprint mtrace;

%macro sortkey(env=prod);
	%do x=1 %to 12;
		%if "&env"="prod" %then
			%do;
				if sorting&x^=0 then
					do;
						/*voeg alle sortings achter elkaar samen*/
						sort&x=input(put(DimGroupingNumber,$2.)||put(sorting&x,z3.),10.);
					end;
			%end;

		%if "&env"="poc" %then
			%do;
				if sorting&x^=0 then
					do;
						/*voeg alle sortings achter elkaar samen*/
						sort&x=input('111'||put(DimGroupingNumber,$2.)||put(sorting&x,z3.),10.);
					end;
			%end;

		%if "&env"="acc" %then
			%do;
				if sorting&x^=0 then
					do;
						/*voeg alle sortings achter elkaar samen*/
						sort&x=input('222'||put(DimGroupingNumber,$2.)||put(sorting&x,z3.),10.);
					end;
			%end;
	%end;
%mend sortkey;

%Macro loop;
	%Do x=1 %to 12;

		proc Sql;
			Create table grp&x as
				Select distinct
					t1.sort&x as Sorting,
					t1.Grouping&x as Grouping
				from WORK.DimGroupingLine as t1
			;
		quit;

	%End;
%Mend loop;

/* mock DimGroupingLine source rows (shape matches MACPRD.DimGroupingLine /
   MACOACC.DimGroupingLine in the original: a DimGroupingNumber key plus
   12 sorting/grouping column pairs) */
data DimGroupingLine_prod;
	length DimGroupingNumber $2
	       Grouping1-Grouping12 $20;
	input DimGroupingNumber $ sorting1 Grouping1 $ sorting2 Grouping2 $;
	datalines;
01 1 Revenue 1 Sales
02 2 Revenue 2 Services
03 1 Cost 3 COGS
04 2 Cost 4 Opex
05 0 Other 5 Misc
;
run;

data DimGroupingLine_acc;
	length DimGroupingNumber $2
	       Grouping1-Grouping12 $20;
	input DimGroupingNumber $ sorting1 Grouping1 $ sorting2 Grouping2 $;
	datalines;
50 1 Revenue 1 Sales
51 2 Revenue 2 Services
52 1 Cost 3 COGS
;
run;

Data DimGroupingLine_prod;
	set DimGroupingLine_prod;

	if trim(DimGroupingNumber) ge "00" and  trim(DimGroupingNumber) le "99";
	%sortkey;
	format sort1--sort12 10.;
run;
Data DimGroupingLine_acc;
	set DimGroupingLine_acc;

	if trim(DimGroupingNumber) ge "00" and  trim(DimGroupingNumber) le "99";
	%sortkey(env=acc);
	format sort1--sort12 10.;
run;
Data DimGroupingLine;
	set DimGroupingLine_prod DimGroupingLine_acc;
run;

%loop;

proc print data=DimGroupingLine;
	title "DimGroupingLine after sortkey encoding";
run;

/* ---- Create Format DIM1GRP (group 1) ---- */
TITLE; FOOTNOTE;
DATA WORK._EG_CFMT;
    LENGTH label $ 55;
    SET WORK.GRP1 (KEEP=Sorting Grouping RENAME=(Sorting=start Grouping=label)) END=__last;
    RETAIN fmtname "dim1grp" type "N";

    end=start;

    OUTPUT;

    IF __last = 1 THEN
      DO;
        hlo = "O";
        label = "Not Specified";
        OUTPUT;
      END;
RUN;

PROC FORMAT LIBRARY=WORK CNTLIN=WORK._EG_CFMT;
RUN;

PROC SQL;
    DROP TABLE WORK._EG_CFMT;
QUIT;

/* ---- Create Format DIM2GRP (group 2) ---- */
TITLE; FOOTNOTE;
DATA WORK._EG_CFMT;
    LENGTH label $ 55;
    SET WORK.GRP2 (KEEP=Sorting Grouping RENAME=(Sorting=start Grouping=label)) END=__last;
    RETAIN fmtname "dim2grp" type "N";

    end=start;

    OUTPUT;

    IF __last = 1 THEN
      DO;
        hlo = "O";
        label = "Not Specified";
        OUTPUT;
      END;
RUN;

PROC FORMAT LIBRARY=WORK CNTLIN=WORK._EG_CFMT;
RUN;

PROC SQL;
    DROP TABLE WORK._EG_CFMT;
QUIT;

/* apply the generated formats to prove the CNTLIN catalog is usable */
title "Generated format catalog (dim1grp, dim2grp)";
proc format library=work fmtlib;
	select dim1grp dim2grp;
run;

data show_fmt;
	set DimGroupingLine_prod(keep=sort1 sort2);
	label1 = put(sort1, dim1grp.);
	label2 = put(sort2, dim2grp.);
run;

proc print data=show_fmt label;
	title "sort1/sort2 rendered through the generated formats";
run;
