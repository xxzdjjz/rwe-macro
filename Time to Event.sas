***************************** General Instructions *****************************;
** 
Purpose: Generates dynamic time to event outputs
including - Quartiles
          - K-M Curve  
          - log-cumulative plots
            This helps identify the PH Assumption
          - survival rate and CI at specific time points
          - maximum time to event where event=1
            This helps identify where to stop tracking survival rates for later time points.

Input: dataset name,
       time variable in numeric format (e.g., pfs, os),
       status variable in (0 1). 1=event, 0=censor (e.g., event, status)
       class variable, both numeric and character, apply in the strata statement (e.g., group)
       time points in numeric format, could list multiple (e.g., 3 6 9 12 18 24 36)
       unit for time,  (e.g., month, week, day, year)
Note that group and time_points can be NULL, just leave them as group_var=, time_points=,

Input datasets examples:
ptid     event   pfs   group   group2
PT83223    0   7.8633    1    Academic
PT82161    1   9.52716   1    Academic
PT82459    1   12.06547  2    Community
         
* Input requirements:
  1) Status variable: please use 0 and 1 to represent censor and event, respectively.            
  2) Group variable: please it blank if you want overall outputs/no group variables.
  3) Time_points variable: to specify the time points where you want the survival rates.
     - Enter a numeric list, separating each time point with a space.
       e.g., To get survival rate at months 3, 6, 9, 12: time_points=3 6 9 12
     - If left blank, the macro will automatically determine the maximum time point
       and provide survival rates at specific intervals.
  4) Unit variable: please specify the unit for the time variable & time points.
     - Acceptable values: day, week, month, year.
     - Case insensitive.
     - Singular and plural forms are both accepted.
/*  %cont_stat(ds=n.pt_rs_bl, cont_varlist=&cont_varlists, class=group, id=ptid) */
 

Output: Time to event Quartiles,
        K-M curves,
        Log-cumulative plots,
        Survival rates and CI,
        Maximum time where event=1

* Notes:
  1) Default survival rate decimal places: 1
  2) There are 2 output formats for Survival rates and CI to choose:
     - point_estimate, (lower_limit, upper_limit) in 2 columns,
     - point_estimate (lower_limit, upper_limit) in 1 column.
  3) If time_points is not specified, you might change the unit to get outputs at different time points.
     But note that the time variable need to be in the same unit for consistency.
  4) The Maximum time where event=1 listed below Survival rates and CI helps determine
     the cutoff points for survival rates when given time points exceed the actual survival time.

** Macro invoke:
%macro get_survival_rate(ds_in=, time_var=, status_var=, group_var=, time_points=, unit=);  
** Example call:
* 1) %get_survival_rate(ds_in=pfs_imwg_test, time_var=pfs_day, status_var=event, group_var=, unit=day);
* 2) %get_survival_rate(ds_in=pfs_imwg_test, time_var=pfs_day, status_var=event, group_var=site_type, time_points=, unit=day);
* 3) %get_survival_rate(ds_in=eos_ttdisc, time_var=ttdisc_mon, status_var=event, group_var=group, time_points=3 6 9 12 24 36 48 60 72 84, unit=month);

********************************************************************************;

%macro get_survival_rate(ds_in=, time_var=, status_var=, group_var=, time_points=, unit=);
* get dynamic maximum time for k-m plot;
  %local max_time base_unit coeff final_max strata_stmt tp warning_flag plot_interval;
** 1) get overall maximum time point for plot;
    proc sql noprint; select max(&time_var) into :max_time_overall from &ds_in; quit;
    %put max_time_overall = &max_time_overall;
** 2) set reference unit;
    %if %lowcase(&unit) = month or %lowcase(&unit) = months %then %let base_unit = 12;
    %else %if %lowcase(&unit) = year or %lowcase(&unit) = years %then %let base_unit = 1;
    %else %if %lowcase(&unit) = week or %lowcase(&unit) = weeks %then %let base_unit = 52;
    %else %if %lowcase(&unit) = day or %lowcase(&unit) = days %then %let base_unit = 365;
    %else %do;
    %put ERROR: Unsupported unit "&unit". Please use in ('month(s)' 'week(s)' 'day(s)' 'year(s)');
    %return;
  %end;
** 3) get maximum time point where event=1 for result output;
  %if %length(&group_var) %then %do;
  * get maximum time point by group;
    proc sql noprint;
      create table max_times as
      select &group_var, max(&time_var) as max_time
      from &ds_in
      where event=1
      group by &group_var;
    quit;
  * get overall maximum time point for plot;  
    proc sql noprint; select max(&time_var) into :max_time from &ds_in where event=1; quit;
  %end;
  %else %do;
    proc sql noprint; 
      create table max_times as
      select max(&time_var) as max_time
      from &ds_in
      where event=1;
    quit;
  %end;  
** 3) dynamic adjust plot max by maximum time point;
**** calculate coefficient;
  %let coeff = %sysevalf(%sysfunc(round(&max_time_overall / &base_unit, 0.01)));
  %put coeff = &coeff;
**** evaluate coefficient to get xlim; 
  %if &coeff <= 0.75 %then %let final_max = %sysevalf(&base_unit * 0.5);
  %else %if &coeff <= 1.25 %then %let final_max = &base_unit;
  %else %if &coeff <= 1.75 %then %let final_max = %sysevalf(1.5 * &base_unit);
  %else %if &coeff <= 2.25 %then %let final_max = %sysevalf(2 * &base_unit);
  %else %if &coeff <= 2.75 %then %let final_max = %sysevalf(2.5 * &base_unit);
  %else %if &coeff <= 3.25 %then %let final_max = %sysevalf(3 * &base_unit);
  %else %if &coeff <= 3.75 %then %let final_max = %sysevalf(3.5 * &base_unit);
  %else %if &coeff <= 4.25 %then %let final_max = %sysevalf(4 * &base_unit);
  %else %let final_max = %sysevalf(%sysfunc(ceil(&coeff)) * &base_unit);
  %put final_max = &final_max;

**** evaluate xlim to get division point;
  %if %lowcase(&unit) = day or %lowcase(&unit) = days %then %do;
    %if %sysevalf(0 <= &final_max and &final_max <= 14) %then %let plot_interval = 1;    
    %else %if %sysevalf(14 < &final_max and &final_max <= 62) %then %let plot_interval = 7;  
    %else %if %sysevalf(62 < &final_max and &final_max <= 183) %then %let plot_interval = 14;  
    %else %if %sysevalf(183 < &final_max and &final_max <= 365) %then %let plot_interval = 30; 
    %else %if %sysevalf(365 < &final_max and &final_max <= 730) %then %let plot_interval = 60; 
    %else %if %sysevalf(730 < &final_max and &final_max <= 1095) %then %let plot_interval = 90;
    %else %if %sysevalf(1095 < &final_max) %then %let plot_interval = 365; 
  %end;

  %if %lowcase(&unit) = week or %lowcase(&unit) = weeks %then %do;
    %if %sysevalf(0 <= &final_max and &final_max <= 8) %then %let plot_interval = 1;   
    %else %if %sysevalf(8 < &final_max and &final_max <= 26) %then %let plot_interval = 2;   
    %else %if %sysevalf(26 < &final_max and &final_max <= 52) %then %let plot_interval = 4;  
    %else %if %sysevalf(52 < &final_max and &final_max <= 104) %then%let plot_interval = 8; 
    %else %if %sysevalf(156 < &final_max) %then %let plot_interval = 12; 
  %end;
  
  %if %lowcase(&unit) = month or %lowcase(&unit) = months %then %do;
    %if %sysevalf(0 <= &final_max <= 12.2) %then %let plot_interval = 1;
    %else %if %sysevalf(12.2 < &final_max <= 36.2) %then %let plot_interval = 3;
    %else %if %sysevalf(36.2 < &final_max <= 60.2) %then %let plot_interval = 6;
    %else %if %sysevalf(60.2 <= &final_max) %then %let plot_interval = 12;
  %end;
 
  %if %lowcase(&unit) = year or %lowcase(&unit) = years %then %do;
    %if %sysevalf(0 <= &final_max and &final_max <= 10) %then %let plot_interval = 1;  
    %else %if %sysevalf(10 < &final_max and &final_max <= 20) %then %let plot_interval = 2; 
    %else %if %sysevalf(20 < &final_max and &final_max <= 50) %then %let plot_interval = 6; 
    %else %if %sysevalf(50 < &final_max) %then %let plot_interval = 10;
  %end; 
  %put plot_interval = &plot_interval;
  
* get dynamic group variable for logrank test;
  %if %length(&group_var) %then %let strata_stmt = strata &group_var / test=logrank;
  %else %let strata_stmt = ;

* proc lifetest;  
  ods graphics on;
    ods select Quartiles CensoredSummary SurvivalPlot LogNegLogSurvivalPlot;
    proc lifetest data=&ds_in method=KM
                  plots=lls plots=loglogs plots=survival(test atrisk(atrisktickonly maxlen=13)=0 to &final_max by &plot_interval)
                  outsurv = CI_&time_var.;
      time &time_var * &status_var(0);
      &strata_stmt;
    run;
  ods graphics off;
  
**** 2-) set up target timing datasets for survival time point;
%if %length(&time_points) %then %do;
    proc sql;
        create table target_time (target_time num);
        %do i = 1 %to %sysfunc(countw(&time_points, %str( )));
            insert into target_time 
            values (%scan(&time_points, &i, %str( )));
        %end;
    quit;
%end;
%else %do;
    proc sql;
        create table target_time as
        select distinct ceil(&time_var / &plot_interval) * &plot_interval as target_time
        from CI_&time_var.
        where _CENSOR_ = 0;
    quit;
%end;

* data manipulating;
**** by group;
  %if %length(&group_var) %then %do;
    proc sql;
      create table out_&time_var as
      select distinct t1.target_time as target_&time_var, t2.&group_var, t2.&time_var, 
/*     t2.survival, t2.sdf_lcl, t2.sdf_ucl, */
        cat(put(round(t2.survival*100, 0.1), 6.1), '%') as pct,
        cat('(', compress(put(round(t2.sdf_lcl * 100, 0.1), 6.1)), '%,', put(round(t2.sdf_ucl * 100, 0.1), 6.1), '%)') as ci,
        cat(put(round(t2.survival*100, 0.1), 6.1), '%', ' (', compress(put(round(t2.sdf_lcl * 100, 0.1), 6.1)), '%,', put(round(t2.sdf_ucl * 100, 0.1), 6.1), '%)') as result
      from target_time as t1 left join CI_&time_var as t2 on t2.&time_var <= t1.target_time
      where t2._CENSOR_ = 0           
      group by t2.&group_var, t1.target_time
      having t2.&time_var = max(t2.&time_var)
      order by t2.&group_var, t1.target_time;
    quit;
  %end;
**** overall;  
  %if %length(&group_var)=0 %then %do;
    proc sql;
      create table out_&time_var as
      select distinct t1.target_time as target_&time_var, t2.&time_var, 
/*     t2.survival, t2.sdf_lcl, t2.sdf_ucl, */
        cat(put(round(t2.survival*100, 0.1), 6.1), '%') as pct,
        cat('(', compress(put(round(t2.sdf_lcl * 100, 0.1), 6.1)), '%,', put(round(t2.sdf_ucl * 100, 0.1), 6.1), '%)') as ci,
        cat(put(round(t2.survival*100, 0.1), 6.1), '%', ' (', compress(put(round(t2.sdf_lcl * 100, 0.1), 6.1)), '%,', put(round(t2.sdf_ucl * 100, 0.1), 6.1), '%)') as result
      from target_time as t1 left join CI_&time_var as t2 on t2.&time_var <= t1.target_time
      where t2._CENSOR_ = 0           
      group by t1.target_time
      having t2.&time_var = max(t2.&time_var)
      order by t1.target_time;
    quit;
  %end;

* output;  
  proc print data=out_&time_var; run;  
  proc print data=max_times; run;
%mend;
