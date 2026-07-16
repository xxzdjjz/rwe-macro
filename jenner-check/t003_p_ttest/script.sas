%macro p_ttest(ds_in=, cont_varlist=, class=, ds_out=);

* T Test;
  proc ttest data=&ds_in;
    class &class;
    var %str(&cont_varlist);
    ods output ttests=ttest_cont_var equality=equal_cont_var;
  run;

* sort for merge;
  proc sort data=ttest_cont_var; by variable; run;
  proc sort data=equal_cont_var; by variable; run;

* based on variance to select method;
  data p_cont_var_&ds_out; /* &ds_out for specifying comparison groups, need to be in char format, see example call. */
    merge ttest_cont_var equal_cont_var(keep=variable probf) ;
    by variable;
    if (probf<0.05  and variances='Unequal') or (probf>=0.05 and variances='Equal');
  run; 
  
  proc print data=p_cont_var_&ds_out; run;
%mend;


/* --- caller added for this bundle: mock 2-group continuous outcome data --- */
/* Mirrors the repo's own documented example call:
   %p_ttest(ds_in=final(where=(group in (3 4))), cont_varlist=age cci avg_mmse,
            class=group, ds_out=g34); */
data final;
  input ptid group age cci avg_mmse;
  datalines;
1 3 68 2 27
2 3 74 0 29
3 3 81 4 22
4 3 65 1 28
5 3 77 3 24
6 4 70 2 26
7 4 83 5 19
8 4 62 0 30
9 4 79 3 23
10 4 71 1 27
;
run;

%p_ttest(ds_in=final(where=(group in (3,4))), cont_varlist=age cci avg_mmse,
         class=group, ds_out=g34);
