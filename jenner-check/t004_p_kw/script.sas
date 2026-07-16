%macro p_kw(ds=, cont_varlist=, class=);

  ods exclude all; * close all ods temp files output;
  
* KW Test;
  proc npar1way data=&ds;
    class &class;
    var &cont_varlist.;
    ods output KruskalWallisTest=p_kw(keep=variable prob);
  run;
  
  ods exclude none; * reset;
  
  proc print data=p_kw; run;
%mend;


/* --- caller added for this bundle: mock 3-group continuous data --- */
/* Mirrors the repo's own documented example call:
   %p_kw(ds=final, cont_varlist=age cci avg_mmse, class=group); */
data final;
  input ptid group age cci avg_mmse;
  datalines;
1 1 68 2 27
2 1 74 0 29
3 1 81 4 22
4 2 70 2 26
5 2 83 5 19
6 2 62 0 30
7 3 66 1 25
8 3 90 3 21
9 3 58 1 28
;
run;

%p_kw(ds=final, cont_varlist=age cci avg_mmse, class=group);
