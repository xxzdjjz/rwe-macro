***************************** General Instructions *****************************;
** 
Purpose: Generates descriptive statistics
including - continuous variable's n(percentage), mean(std), median(q1,q3), (min,max)
          - categorical variable's cleaning (%cate_dummy)
            * For data with >2 levels within a single categorical variable,
              create new varlist with each value in 1/0.
              e.g., race in (1 2 3 4), will be separated into race_1-race_4 with each value in 1/0.
            * Will output a cleaned dataset and a new cate_varlist. 
            * Remember to use the new outputs (dataset, cate_varlist) for further calculation.  
          - categorical variable's n(percentage) or n, percentage
          - p values in different methods:
            -1) continuous 2 groups parametric: T-Test
              * Note that the macro will automatically select p-values based on variance.
            -2) continuous 2 groups non-parametric: Wilcoxon's Signed Rank Test
              * Note that the macro will automatically use exact p-value if n<=5.
            -3) continuous >2 groups parametric: ANOVA
            -4) continuous >2 groups non-parametric: Kruskal-Wallis Test
            -5) categorical >=2 groups - Chi-square or Fisher Exact Test
              * Note that the macro will automatically use Fisher Exact if expectation<=5.

Input: dataset name (some macros in&out serparately),
       list of variables separated by ' ' (e.g., age index_date OR race gender),
       class variable, apply in the CLASS statement (e.g., group)
       id variable, (for group counts only), the subject identifier variable (e.g., enrolid, ptid).

Input datasets examples:
1) has nlevel>2 for categorical vars. Need to run %cate_dummy before calculation.
ptid     gender   race   age    group
PT83223    0       1      75      1
PT82161    1       3      81      1
PT82459    1       4      76      2       

2) all cleaned. Calculate directly by using descriptive/p-value calculation macros.
enrolid  gender  race_1 race_2 race_3 race_4   age  group
PT29412    1       1      0      0      0       72    n2
PT31828    1       0      0      0      1       65    n3

3) Allow multiple entries per patient. But separate them from patient-level data for accurancy.
ptid    group   insurance_type
PT87881   1          1  
PT87881   1          3  
PT90551   4          3  
PT90833   3          0
         
* Input requirements:
  1) For categorical variables, please use numbers to represent the values of each level.            
  e.g., 1) Using 1/0 for variables with number of level=2.
         * gender in (female male) is not allowed.
        2) Using race in (1 2 3 4) to represent Caucasian, African, Asian, Other.
         * For variable with number of level>2:
         - use consecutive numbers starting from 1 to represent each level.
         - use %cate_dummy() before calculation.
  2) The macro set &class=99 for the overall calculation.
     The macro will get distinct values for the class variable,
     so please make sure - either the &class variable is in numeric (e.g., group in (2 3 4)).
                         -     or modify the statement as needed (e.g., &class='99').
   * Not require to be numeric.
     Not require consecutive numbers starting from 1 to represent each level.
  3) For convenience, create global &cont/cate_varlist and using it to invoke macros also works.
  e.g.,
/*  %let &cont_varlists=age index_date; */
/*  %cont_stat(ds=n.pt_rs_bl, cont_varlist=&cont_varlists, class=group, id=ptid) */
 

Output: Cleaned Continuous/Categorical statistics/p-values for all variables in the varlist.

* Notes:
  1) Default decimal places:
                            mean:2,
                            std:3,
                            percentage:2,
                            all other values retain the original data's decimal places.
  2) Percentages use the total number of patients in each group as the denominator.
  
**
********************************************************************************;


****************** Part 1: Continuous Descriptive Statistics *******************;

******* Continuous variable, descriptive statistics: mean, std, median, IQR value, MinMax;
**

Purpose: Generates descriptive statistics for continuous variable.

Input: 
  - dataset name, 
  - all continuous variables need to be calculated (separated by ' '),
  - class variable name,
  - id variable name
  
Output: descriptive statistics for each variable in the input varlist.

Output format:
  order variable stats          group1-groupn
                 n(percentage)
                 mean(std)
                 median(q1,q3)
                 (min,max)

Note: 
  1) The final data will maintain the order of variables as listed in cont_varlist.
  2) The macro utilizes "set cont_:" to set output datasets,
     need to check if any data naming with the prefix cont_ will be deleted at the beginning.

Example call:
%cont_stat(ds=final(where=(group in (2 3))), cont_varlist=age cci avg_mmse, class=group, id=ptid);

**
********;

%macro cont_stat(ds=, cont_varlist=, class=, id=);
proc datasets library=work nolist; delete cont:; quit; /* delete all temporary starts with cont: */

* create class=99 for the overall calculation;
  data ds_cont;
    set &ds;
    output;
    &class=99; * modify if needed;
    output;
  run;  
  
* loop each variable in the varlist;
/* 1 variable at a time give clear output dataset. */
  %do i = 1 %to %sysfunc(countw(&cont_varlist));
  %let cont_var = %scan(&cont_varlist, &i);

* create macro variables for percentage calculation;  
  proc sql; select count(distinct &class) into :n_group from ds_cont; quit; * get total number of distinct values for &class;
  proc sql; select distinct &class into :group_value separated by ' ' from ds_cont; quit; * get distinct values for &class;
/* loop each class variable to get count for each class */
  %do j = 1 %to &n_group;
    %let value = %scan(&group_value, &j);
    proc sql; select count(distinct &id) into :&class._&value from ds_cont where &class=&value; * get total number of patients for individual &class (i.e., denominator);
    %put &&&class._&value;
  %end;

* proc means;
    proc means data=ds_cont noprint;
      class &class;
      var &cont_var.;
      output out=ms_&cont_var.(where=(_type_^=0)) n=count mean=mean std=std median=median q1=q1 q3=q3 min=min max=max; * add _type_=0 if need total;
    run;
      
* data manipulation;      
    data cont_&cont_var;
      length variable $30. n meanstd IQR minmax $30. perc $10.;
      set ms_&cont_var;
    * stats manipulation; 
      %do j = 1 %to &n_group; * percentage calculation;
      %let value = %scan(&group_value, &j);
        if &class=&value then perc=strip(put(100*count/&&&class._&value, 8.2)||'%');
      %end; 
      order=&i;
      variable=%tslit(&cont_var.);
      n=strip(put(count, best.))||' ('||strip(perc)||')';
      meanstd=strip(put(mean, 8.2))||' ('||strip(put(std, 8.3))||')'; * Modify as needed;
      IQR=strip(put(median, best.))||' ('||strip(put(q1, best.))||', '||strip(put(q3, best.))||')';
      minmax='('||strip(put(min, best.))||', '||strip(put(max, best.))||')';
      
      drop _FREQ_ _TYPE_ count max mean median min q1 q3 std perc;
    run;
  %end;

* set together; 
/* Note: please check if any data with the prefix cont_ should not be included. */
  data stat_cont_0; retain variable &class n meanstd IQR minmax; set cont_:; by order &class; run;

* transpose for easy review;
  proc transpose data=stat_cont_0 out=stat_cont(rename=(_NAME_=stat)) prefix=&class;
    by order variable;
    id &class;
    var n meanstd IQR minmax;
  run;  
  
  proc print data=stat_cont; run;
%mend;
  
* invoke;
/* %cont_stat(ds=, cont_varlist=, class=, id=); */

************************** Part 2: Continuous P-values ***************************;

******** Continuous variable, two groups parametric mean comparison - T-Test;
**

Purpose: Generates p-values using T-Test.

Input: 
  - input dataset name, 
  - all continuous variables need to be calculated separated by ' ',
  - class variable name,
  - output dataset name
  
Output: p-values for each variable in the input varlist.

Output format: 
  variable method variance tValue DF Probt(p-value) ProbF(for method selection)

Note: 
  1) F Test to assess if variances between groups are equal.
  2) Automatically apply: Pooled-Equal, Satterthwaite-Unequal.

Example call:
%p_ttest(ds_in=final(where=(group in (3 4))), cont_varlist=age cci avg_mmse, class=group, ds_out=g34);

**
********;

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

* invoke;
/* %p_ttest(ds_in=, cont_varlist= , class= , ds_out=); */

******** Continuous variable, two groups non-parametric mean comparison - Wilcoxon's Signed Rank Test;
**

Purpose: Generates p-values using Wilcoxon's Signed Rank Test.

Input: 
  - input dataset name, 
  - all continuous variables need to be calculated (separated by ' '),
  - class variable name,
  - output dataset name
  
Output: p-values for each variable in the input varlist.

Output format: 
  variable xp2_wil/p2_wil depends on the sample size.

Note: 
  1) If number of group>2, the p-value provided will automatically be p_kw.
     The macro does not keep it in the output dataset.
  2) When sample size less than 5, the exact statement will automatically be applied.
   * The condition can be adjusted by editing the if statement in _null_ dataset.

Example call:
%p_wil(ds_in=final(where=(group in (2 4))), cont_varlist=age index_date, class=group, ds_out=g24);

**
********;

%macro p_wil(ds_in=, cont_varlist=, class=, ds_out=);

* create local macro var for p value method;
  %local exact;
  
* Get sample size for each group;
  proc sql;
    create table sample_size as
    select &class, count(*) as n
    from &ds_in
    group by &class;
  quit;

* See if sample size >5;
  data _null_;
    set sample_size;
    if n<5 then call symputx('exact', 1);
    else call symputx('exact', 0);
  run;
  %put &exact;

* Select the corresponding p value based on sample size;
  %if &exact=1 %then %do;
    proc npar1way data=&ds_in wilcoxon;
      class &class;
      var %str(&cont_varlist);
      exact wilcoxon; * Apply Exact Wilcoxon Test;
      output out=p_wil_&ds_out(keep=_var_ xp2_wil); * keep Exact 2 sided p-value;
    run;
  proc print data=p_wil_&ds_out; format xp2_wil PVALUE6.4; run;
  %end;
  %else %do;
    proc npar1way data=&ds_in wilcoxon;
      class &class;
      var %str(&cont_varlist);
      output out=p_wil_&ds_out(keep=_var_ p2_wil); * keep 2 sided p-value;
    run;
  proc print data=p_wil_&ds_out; format p2_wil PVALUE6.4; run;
  %end;
  
%mend;

* invoke;
/* %p_wil(ds_in=, cont_varlist=, class=, ds_out=); */

******** Continuous variable, multiple groups parametric mean comparison - ANOVA;
**

Purpose: Generates p-values using ANOVA.

Input: 
  - input dataset name, 
  - all continuous variables need to be calculated (separated by ' '),
  - class variable name
  
Output: p-values for each variable in the input varlist.

Output format: 
  variable ProbF order

Note: 
  1) The final data will maintain the order of variables as listed in cont_varlist.
  2) The macro uses "set oa_:" for setting output datasets,
     so please check if any data with the prefix oa_ should not be included.

Example call:
%p_anova(ds=final, cont_varlist=age index_date, class=group);

**
********;

%macro p_anova(ds=, cont_varlist=, class=);

* loop each variable in the varlist;
/* have to do 1 variable at a time because MODEL Statement can only include one dependent variable at a time. */
  %do i = 1 %to %sysfunc(countw(&cont_varlist));
  %let cont_var = %scan(&cont_varlist, &i);

* ANOVA;
    proc anova data=&ds plots(maxpoints=500000);
      class &class;
      model &cont_var=&class;
      ods output overallanova=oa_&cont_var;
    run;

* add i for sort;
    data oa_&cont_var; set oa_&cont_var; order=&i; run;

  %end;

* data manipulation;
  data p_oa; length dependent $30.; set oa_:(where=(source='Model')); keep dependent order ProbF; run;
  proc sort data=p_oa; by order; run;
  
  proc print data=p_oa; run;
%mend;

* invoke;
/* %p_anova(ds=, cont_varlist=, class=); */

******** Continuous variable, multiple groups non-parametric mean comparison - Kruskal-Wallis Test;
**

Purpose: Generates p-values using Kruskal-Wallis Test.

Input: 
  - input dataset name, 
  - all continuous variables need to be calculated separated by ' ',
  - class variable name
  
Output: p-values for each variable in the input varlist.

Output format: 
  variable Prob

Note:
  1) The final data will maintain the order of variables as listed in cont_varlist.

Example call:
%p_kw(ds=final, cont_varlist=age cci avg_mmse, class=group);

**
********;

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

* invoke;
/* %p_kw(ds=, cont_varlist=, class=); */

****************** Part 3: Categorical Data Cleaning/Preparation *******************;

******** Categorical variable, data cleaning:
**

Purpose: For data with >2 levels within a single categorical variable,
         separate into a new variable list with each value in 1/0.

Input: 
  - input dataset name, 
  - all categorical variables need to be calculated (separated by ' '),
  - output dataset name,
  - macro variable name for the output(new) categorical variable list 
  
Output: newly created dataset and categorical variable list.

Output format: 
  newly generated dataset, with the name specified in &ds_out.
  newly generated categorical variable list, with the name specified in &out_var.

Note:
  1) All the categorical variables (regardless of the number of levels) can be included.
     The macro will automatically check the number of levels, clean those with >2 levels.
     For variables with 2 levels, it will leave them as is and add them to the new varlist.
  2) Please make sure to use consecutive numbers starting from 1 to represent each level.
     e.g., 1) gender in 1/0. f/m are not allowed.
           2) race in (1 2 3 4) to represent Caucasian, African, Asian, Other.
  3) The outputs could be used in categorical descriptive stats/p-values macros.
     See Example call in the corresponding macros.
     Remember to use the new variable list and the new dataset simultaneously.


Example call;
/* %let new_dummy_vars; * must create the new varlist as a macro variable before running the macro; */
/* %cate_dummy(ds_in=a, cate_varlist= race_dm gender region_dm , ds_out=b, out_var=new_dummy_vars); */
/* %put &new_dummy_vars; * for checking the new varlist. Below is the new varlist: */
/* race_dm_1 race_dm_2 race_dm_3 race_dm_4 gender region_dm_1 region_dm_2 region_dm_3 region_dm_4 region_dm_5 */

**
********;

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

* invoke;
/* %let new_dummy_vars; * modify macro variable name if needed; */
/* %cate_dummy(ds_in=, cate_varlist=, ds_out=, out_var=new_dummy_vars); */
/* %put &new_dummy_vars; * for checking the new varlist.; */

****************** Part 4: Categorical Descriptive Statistics *******************;

******** Categorical variable, descriptive statistics: frequency and percentage;        
**

Purpose: Generates descriptive statistics for categorical variable.

Input: 
  - dataset name, 
  - all categorical variables need to be calculated (separated by ' '),
  - class variable name,
  - id variable name,
  - keep/format option
  
Output: descriptive statistics for each variable in the input varlist.

Output format: Choose the output format by specify '&keep'.
  'keep=1': variable, count percentage in 2 columns.
  'keep=0': variable, count(percentage) in 1 column.

Note: 
  1) Please use 1/0 to flag the categorical variable for frequency counts.
  2) By default, percentage rounds to 2 decimal places.
  3) The percentage denominator is the total number of patients in each group.
  4) Freq and Perc will use the distinct values of &class as corresponding suffixes to differentiate.
   * Neither require numeric formats nor consecutive numbers starting from 1.
   * The macro will automatically get the distinct values of &class and set them as suffixes.
  5) Please choose the output format according to your needs.
  
Example call;
* basic example:
%cate_stat(ds=final, cate_varlist=race_dm region_dm, class=group, id=ptid, keep=0);

* using the cleaned data and varlist generated by %cate_dummy:
%cate_stat(ds=b, cate_varlist=&new_dummy_vars, class=group, id=ptid, keep=1);

**
********;
                
%macro cate_stat(ds=, cate_varlist=, class=, id=, keep=);

* create class=99 for the overall calculation;
  data ds_cate;
    set &ds;
    output;
    &class=99; * modify if needed;
    output;
  run;  

* create macro variables for percentage calculation;  
  proc sql; select count(distinct &class) into :n_group from ds_cate; quit; * get total number of distinct values for &class;
  proc sql; select distinct &class into :group_value separated by ' ' from ds_cate; quit; * get distinct values for &class;
/* loop each class variable to get count for each class */
/* 1 variable at a time give clear output dataset. */
  %do i = 1 %to &n_group;
    %let value = %scan(&group_value, &i);
    proc sql; select count(distinct &id) into :&class._&value from ds_cate where &class=&value; * get total number of patients for individual &class (i.e., denominator);
    %put &&&class._&value;
  %end;

* freqency count;
  proc means data=ds_cate noprint;
    class &class;
    var &cate_varlist;
    output out=n_cate_var(where=(_type_^=0)) sum=;
  run;

* data manipulation;
  proc transpose data=n_cate_var(drop=_Type_ _freq_)  out=num_cate_var prefix=&class;
    id &class;
  run;

  data cate_stat;
    length n_: comb_: perc: $15.;
    set num_cate_var(rename=(_name_=variable));
    %do i = 1 %to &n_group;
      %let value = %scan(&group_value, &i);
    * stats manipulation;       
      n_&value=strip(put(&class.&value, comma15.));
      perc_&value=strip(put(100 * &class.&value / &&&class._&value, 8.1)||'%');
      comb_&value=strip(n_&value)||' ('||strip(perc_&value)||')';
    %end;
    * choose the output format;
    %if &keep=1 %then %do; keep variable n_: perc_:; %end; * n and percentage in different columns;
    %if &keep=0 %then %do; keep variable comb_:; %end; * n (percentage) in a single column;
  run;  
  
  proc print data=cate_stat; run;
%mend;

* invoke;
/* %cate_stat(ds=, cate_varlist=, class=, id=, keep=); */

************************** Part 5: Categorical P-values ***************************;

******** Categorical variable, two categories x >=2 groups - Chi-square or Fisher Exact:
**

Purpose: Generates p-values using Chi-square/Fisher Exact Test based on expectation.

Input: 
  - input dataset name, 
  - all categorical variables need to be calculated (separated by ' '),
  - class variable name
  
Output: p-values for each variable in the input varlist.

Output format: 
  variable statistics(method depends on the expectation) Prob

Note: 
  1) The macro will automatically calculate expectations for each variable,
     and choose the corresponding p-value calculation methods.
     Expectation<=5: Fisher Exact Test, Expectation>5: Chi-Square Test.
  2) Add a flag='sparse' for cases with extremely small or zero expected counts.
  
Example call;
* basic example:
%p_cate(ds=n.pt_rs_bl(where=(group in (2 3))), cate_varlist=gender race_dm region_dm, class=group);

* using the cleaned data and varlist generated by %cate_dummy:
%p_cate(ds=b, cate_varlist=&new_dummy_vars, class=group);

**
********;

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
  
* invoke;
/* %p_cate(ds=, cate_varlist=, class=); */

************************** Part 6: Paired Tests P-values ***************************;

******** Patient-level data into matched pairs, and get p-values via corresponding methods:
**

Purpose: Transpose patient-level analytical data by MatchID, and calculate p-values.

Input: 
  - patient-level analytical data, with MatchID/group 
  - all continuous and categorical variables separately, need to be calculated (separated by ' ')
  - class variable distinct values into base and compare respectively, note: diff=compare-base

  input data key structure: patient-level analytic datasets with MatchID and group info.

  **data patient_level;
  **  input enrolid MatchID drug_cohort $ systolic diastolic;
  **  datalines;
  **  1001 1 Base 119.58 76.42
  **  1002 1 Treat 116.18 78.94
  **  1003 2 Base 120.81 81.76
  **  1004 2 Treat 115.2 80.69
  **  1005 3 Base 119.17 81.19
  **  1006 3 Treat 122.38 76.98
  **  ;
  **run
  
Output: transposed analytic datasets for p-value calculation and paired tests p-value.

Output format: 
  variable statistics(method depends on the expectation) Prob

Note:
  1) Use the output data from %reshape for paired tests (%paired_p_cont/cate)
  2) The macro will automatically choose paired t-test/Wilcoxon signed-rank test
     based on Shapiro-Wilk Test for normality.
  3) The macro will automatically calculate expectations for each variable,
     and choose the corresponding p-value calculation methods.
     Expectation<5: Fisher Exact Test, Expectation>=5: Chi-Square Test.
  4) If any groups has all 0 value for a variable, the macro will skip the
     p-value calculation part and give p-value = .
     
Example call;
* assign varlists:
%let varlist = systolic diastolic;
* restructure and continuous paired tests:
%reshape(patient_level, &varlist, drug_cohort, Base, Treat, test); * reshape
%paired_p_cont(ds=test, cont_varlist=&varlist, out=num_p); * paired t-test or wilcoxon based on normality
* restructure and categorical tests:
%reshape(final, &cate_varlist, drug_cohort, A, C, wide_with_diffs_cate); * reshape
%paired_p_cate(ds=wide_with_diffs_cate, cate_varlist=&cate_varlist) * McMemar's based on expectation;

**
********;

%macro reshape(ds_in, varlist, by, base, compare, ds_out);
data ds_in_; set &ds_in; if &by.="&base." then by_='1'; if &by.="&compare" then by_='2'; run;
proc sort data=ds_in_; by MatchID by_; run;
proc transpose data=ds_in_ out=long_matched;
  by MatchID by_ ;
  var &varlist. ;
run;
data long_rename;
  length VName $30.;
  set long_matched;
  VName=catx('_', _NAME_, by_);
run;  
proc transpose data=long_rename out=wide_matched(drop=_name_);
    by MatchID;
    id VName;
    var col1;
run;
* calculate differences per var;
    %local dsid varnum i name basename compvar pos;
    
    /* get number of variables */
    %let dsid = %sysfunc(open(wide_matched));
    %let varnum = %sysfunc(attrn(&dsid, nvars));

    data &ds_out;
        set wide_matched;

        %do i = 1 %to &varnum;
            %let name = %sysfunc(varname(&dsid, &i));

            /* calculate differences per var */
            %if %upcase(%substr(&name, %eval(%length(&name)-1))) = _1 %then %do;
                %let basename = %substr(&name, 1, %eval(%length(&name)-2));  /* get variable name */
                %let compvar  = &basename._2;
                %let pos = %sysfunc(varnum(&dsid, &compvar));

                /* get differences if any */
                %if &pos > 0 %then %do;
                    &basename._diff = &compvar  - &name;
                %end;
            %end;
        %end;
    run;

    %let rc = %sysfunc(close(&dsid));
%mend;

%macro paired_p_cont(ds=, cont_varlist=, out=);
  %local i var diffvar norm_p testtype max1 max2 skip;

  %do i=1 %to %sysfunc(countw(&cont_varlist));
    %let var = %scan(&cont_varlist, &i);
    %let diffvar = &var._diff;
    
/* Step 0: Check max(&var._1) or max(&var._2) = 0: delete the variable if any group has all 0. */
    proc sql noprint;
      select max(&var._1), max(&var._2)
      into :max1, :max2
      from &ds;
    quit;

    %let skip = 0;
    %if %sysevalf(&max1 = 0) or %sysevalf(&max2 = 0) %then %let skip = 1;

    %if &skip = 1 %then %do;
      data result_&var;
        length variable $32 test $16;
        variable = "&var";
        test = "Skipped (Max=0)";
        p_value = .;
      run;
    %end;
    %if &skip = 0 %then %do;
    /* Step 1: Test for normality */
    ods output TestsForNormality=norm_&var;
    proc univariate data=&ds normal;
      var &diffvar;
    run;

    data _null_;
      set norm_&var;
      if Test = "Shapiro-Wilk" then call symputx("norm_p", pValue);
    run;
    %put norm_p=&norm_p;
    /* Step 2: Choose and run test */
    %if %sysevalf(&norm_p > 0.05) %then %do;
      %let testtype = ttest;
      ods output TTests=ttest_&var;
      proc ttest data=&ds;
        paired &var._1*&var._2;
      run;
    %end;
    %else %do;
      %let testtype = wilcoxon;
      ods output TestsForLocation=wilcox_&var;
      proc univariate data=&ds;
        var &diffvar;
      run;
    %end;

    /* Step 3: Extract p-value */
    data result_&var;
      length variable $32 test $16;
      %if &testtype = ttest %then %do;
        set ttest_&var (rename=(Probt=p_value)); /* or Satterthwaite depending on output */
        variable = "&var";
        test = "Paired t-test";
        format p_value PVALUE6.4; 
      %end;
      %else %do;
        set wilcox_&var (where=(Test="Signed Rank") rename=(pValue=p_value));
        variable = "&var";
        test = "Wilcoxon";
        format p_value PVALUE6.4; 
      %end;
      keep variable test p_value;
    run;
  %end;  
  %end;

  /* Step 4: Combine all results */
  data &out.;
    set
    %do i=1 %to %sysfunc(countw(&cont_varlist));
      result_%scan(&cont_varlist, &i)
    %end;
    ;
  run;
  proc print data=&out.; run;
%mend;

* invoke;
/* %reshape(ds_in=, varlist=, by=, base=, compare=, ds_out=) */
/* %paired_p_cont(ds=, cont_varlist=, out=) */

%macro paired_p_cate(ds=, cate_varlist=);
  %local i cate_var nexp exp_nchk max1 max2 skip;
* loop each variable in the varlist;
/* have to do 1 variable at a time because TABLE Statement can only include one dependent variable at a time. */
    %do i = 1 %to %sysfunc(countw(&cate_varlist));
    %let cate_var = %scan(&cate_varlist, &i);
    
    /* Step 0: Check max = 0 for either side */
    proc sql noprint;
      select max(&cate_var._1), max(&cate_var._2)
      into :max1, :max2
      from &ds;
    quit;

    %let skip = 0;
    %if %sysevalf(&max1 = 0) or %sysevalf(&max2 = 0) %then %let skip = 1;

    %if &skip = 1 %then %do;
      data p_&cate_var.;
        length variable $256 Statistic $28.;
        variable = "&cate_var";
        Statistic = "Skipped (Max=0)";
        Prob = .;
      run;
    %end;
    %if &skip = 0 %then %do;
* check if expectation >5;
        proc freq data=&ds noprint;
            tables &cate_var._1*&cate_var._2/agree expected out=Exp_&cate_var. outexpect; /*get the expected by outexpect option*/
        run;
        proc sql; select count(*) into :nexp from Exp_&cate_var. where expected<5; quit;
        proc sql; select count(*) into :exp_nchk from Exp_&cate_var.; quit;
* p value cleaning;
**** 1) Expectations<=5;
        %if &nexp>0 or &exp_nchk<4 %then %do;
/* McNemars Exact Test */
                  
        ods output McNemarsTest = mcnemar_&cate_var.;
        proc freq data=&ds;
          tables &cate_var._1*&cate_var._2 / agree expected;
          exact mcnem;
        run; 
                                 
/* p value manipulation */
            data p_&cate_var.;
            length Statistic $28.;
                set mcnemar_&cate_var.;
                variable=substr(scan(table, 2), 1, length(scan(table, 2)) - 2);
                Statistic='Expectations < 5';  
                Prob=input(exactprob, best.);
                format Prob PVALUE6.4; 
                keep variable statistic prob;
            run;
        %end;

**** 2) Expectations>5;
        %if &nexp<=0 and &exp_nchk=4 %then %do;
              
         ods output McNemarsTest = mcnemar_&cate_var.;
        proc freq data=&ds;
          tables &cate_var._1*&cate_var._2 / agree expected;        
        run;
        
         data p_&cate_var.;
            length Statistic $28.;
                set mcnemar_&cate_var.;
                variable=substr(scan(table, 2), 1, length(scan(table, 2)) - 2);
                Statistic='Expectations>=5';  
                Prob=input(prob, best.);
                format Prob PVALUE6.4; 
                keep variable statistic prob;
            run;
        %end;
        %end;
        
* Set all categorical p values together;
        %if &i = 1 %then %do;
     data mcnemar_all; set p_&cate_var.; run;
    %end;
    %else %do;
     proc append base=mcnemar_all data=p_&cate_var. force; run;
    %end;       
    %end;
    proc print data=mcnemar_all; var variable Statistic Prob; run;
%mend; 
* invoke;
/* %reshape(ds_in=, varlist=, by=, base=, compare=, ds_out=) */
/* %paired_p_cate(ds=, cate_varlist=) */