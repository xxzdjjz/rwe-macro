%macro cate_dummy(ds_in=, cate_varlist=, ds_out=, out_var=);

* create local macro var;
  %local i j cate_var nlevels dummy_var new_vars;
  %let new_vars=;
  
  data &ds_out; set &ds_in;
* loop each variable in the varlist;
/* have to check number of levels for each categorical variable at a time. */
  %do i = 1 %to %sysfunc(countw(&cate_varlist));
  %let cate_var = %scan(&cate_varlist, &i);

* get number of levels for categorical variable;
  proc sql; select count(distinct &cate_var) into :nlevels from &ds_in; quit;
  
* for categorical variables with more than 2 levels:
  create n new dummy variables, each with 2 levels (0/1 flags) for each original level.
/* Note: Please use numbers to represent the values of each level. 
   e.g., distinct race = 1 2 3 4, represents Caucasian, African American, Asian, Other/unknown separately. */;  
    %if &nlevels > 2 %then %do;
      %do j = 1 %to &nlevels;
        %let dummy_var=&cate_var._&j;
        data &ds_out;
          set &ds_out;
          if &cate_var =  &j then &dummy_var = 1;
          else &dummy_var = 0;
        run;
        %let new_vars=&new_vars &dummy_var;
      %end;
   %end;
* for categorical variables has 2 (or less) levels:
  keep the original variable name into the new variable list;   
   %if &nlevels<=2 %then %do;
     %let new_vars=&new_vars &cate_var;
   %end;
  %end;
  %let &out_var=&new_vars; * could use the new varlist for categorical p value calculation directly. See example call for categorical p value calculation.;
%mend;


/* --- caller added for this bundle: mock 4-level race variable --- */
/* Mirrors the repo's own documented example call:
   %cate_dummy(ds_in=a, cate_varlist=race_dm gender region_dm, ds_out=b, out_var=new_dummy_vars); */
data a;
  input ptid race_dm gender;
  datalines;
1 1 1
2 2 0
3 3 1
4 4 0
5 1 1
6 2 0
7 3 1
8 4 0
;
run;

%let new_dummy_vars;
%cate_dummy(ds_in=a, cate_varlist=race_dm gender, ds_out=b, out_var=new_dummy_vars);
%put new_dummy_vars=&new_dummy_vars;

proc print data=b; run;
