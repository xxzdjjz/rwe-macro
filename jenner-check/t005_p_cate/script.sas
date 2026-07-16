%macro p_cate(ds=, cate_varlist=, class=);
  %local ngroup nvalue nexp exp_nchk;
  
* loop each variable in the varlist;
/* have to do 1 variable at a time because TABLE Statement can only include one dependent variable at a time. */
  %do i = 1 %to %sysfunc(countw(&cate_varlist));
  %let cate_var = %scan(&cate_varlist, &i);
  
* get crosstab number;
  proc sql; select count(distinct &class) into :ngroup from &ds.; quit;  
  proc sql; select count(distinct &cate_var) into :nvalue from &ds.; quit;
* check if expectation >5;
  proc freq data=&ds;
    tables &cate_var.*&class./chisq expected out=Exp_&cate_var. outexpect; /*get the expected by outexpect option*/
  run;
  proc sql; select count(*) into :nexp from Exp_&cate_var. where expected<5; quit;
  proc sql; select count(*) into :exp_nchk from Exp_&cate_var.; quit;

* p value cleaning;
**** 0) 1 level only;
   %if &nvalue.<=1 %then %do;
     data p_&cate_var.;
       length variable $30. statistic $28. cValue1 $6. flag $10.;
       variable = "&cate_var.";
       statistic = "N/A";
       cValue1 = "NA";
       flag = "1level";
     run;
   %end;

   %else %do;
**** 1) Expectations<5;
    %if &nexp.>0 or &exp_nchk.<&ngroup.*&nvalue. %then %do;
/* Fisher Exact Test */
      proc freq data=&ds;
        tables &cate_var.*&class./fisher; 
        ods output fishersexact=fisher_&cate_var.;
      run;  
/* p value manipulation */
      data p_&cate_var.;
        length Statistic $28. variable $30. flag $10.;
        set fisher_&cate_var.(where=(Name1='XP2_FISH'));
        variable=scan(table,2);
        Statistic=Name1;
        %if &exp_nchk. < %eval(&ngroup. * &nvalue.) %then %do;
          flag = "sparse";
        %end;
        %else %do;
          flag = "";
        %end;
        keep variable statistic cValue1 flag;
      run;        
    %end;

**** 2) Expectations>5;
    %if &nexp.=0 and &exp_nchk=&ngroup.*&nvalue.%then %do;
/* Chi-Square Test */
      proc freq data=&ds;
        tables &cate_var.*&class./chisq;
        ods output chisq=chisq_&cate_var.;
      run;
/* p value manipulation */
      data p_&cate_var.;
      length variable $30. cValue1 $6. flag $10.;
        set chisq_&cate_var.(where=(statistic='Chi-Square'));
        variable=scan(table,2);
        if prob<.0001 then cValue1='<.0001';
        else cValue1=put(prob,6.4); 
        %if &exp_nchk. < %eval(&ngroup. * &nvalue.) %then %do;
          flag = "sparse";
        %end;
        %else %do;
          flag = "";
        %end;
        keep variable statistic cValue1 flag;
      run;
    %end;
   %end;
   
* Set all categorical p values together;
    %if &i = 1 %then %do;
     data chisq_all; set p_&cate_var.; run;
    %end;
    %else %do;
     proc append base=chisq_all data=p_&cate_var. force; run;
    %end;   
  %end;
  proc print data=chisq_all; run;
%mend;


/* --- caller added for this bundle: mock 2-level categorical data (2 groups),
   sized so cell expectations exceed 5 and the Chi-Square branch runs --- */
/* Mirrors the repo's own documented example call:
   %p_cate(ds=n.pt_rs_bl(where=(group in (2 3))), cate_varlist=gender race_dm region_dm,
           class=group); */
data final;
  input ptid group gender;
  datalines;
1  1 1
2  1 1
3  1 0
4  1 1
5  1 0
6  1 1
7  1 1
8  1 0
9  1 1
10 1 0
11 2 0
12 2 0
13 2 1
14 2 0
15 2 0
16 2 1
17 2 0
18 2 0
19 2 1
20 2 0
;
run;

%p_cate(ds=final, cate_varlist=gender, class=group);
