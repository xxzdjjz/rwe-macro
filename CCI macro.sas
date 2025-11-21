/***********************************************************************************************   
* Macro Purpose: Used to calculate Charlson Comorbidity Index (CCI) score for each patient.    *
*                                                                                              *
* Name: Charlson Marco                                                                         *                                                                    
*                                                                                              *
* Input: Combined services and/or outpatient data sorted by patient unique id                  *
*        variable with select diagnosis variables.                                             *
*                                                                                              *
* Output: Select name of output data set.                                                      *
*                                                                                              *
* Array_DX: List of diagnosis code variable(s) from select data.                               *
*                                                                                              *
* ID: Unique patient identifier specific to the database.                                      *
*                                                                                              *
* SHA (yes-1/no-0): Is data from Symphony/SHA? 1 or 0                                          *
*                                                                                              *
* ICD_ver: to clarify ICD9/ICD10 Diagnosis Version.                                            *
*          For Truven MarketScan, use DXVER: Diagnosis Version ('9':ICD-9-CM,'0':ICD-10-CM);   *
*          For Other database, please search on data doc.                                      *
*                                                                                              *
* SVC_DATE:Service date.It will help to estimate diagnosis version if there are no diagnosis   *
*          version variables in the database. ICD-10 Implementation Date is October 1, 2015    *
*          If there is ICD_ver then put SVC_DATE MISSING!                                      *
*                                                                                              *
* Date Completed: 04/2023                                                                      *
*                                                                                              *
* Modif. History:                                                                              *
*                     Date   Author         Description of the change                          *
*                                                                                              *                                                                             
***********************************************************************************************/


*!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
! WARNING: INPUT DATA SET MUST BE SORTED BY PATIENT UNIQUE ID
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!;

****************************************************************************************************************************;
* Macro Example Guidelines 
*
* Truven;
* %Charlson(Input=Truven_In, Output=Truven_Out, Array_DX=%str(dx1 - dx5 pdx), ID=enrorlid, SHA=0, ICD_ver=dxver, SVC_DATE=);
* !!!!!! If there is ICD_ver then put SVC_DATE MISSING!!!!!!
*
* Optum;
* %Charlson(Input=Optum_In, Output=Optum_Out, Array_DX=%str(diag), ID=patid, SHA=0, ICD_ver=, SVC_DATE=SVCDATE);
*
* Optum transposed;
* %Charlson(Input=Optum_In, Output=Optum_Out, Array_DX=%str(diag1 - diag#), ID=patid, SHA=0, ICD_ver=, SVC_DATE=SVCDATE);
*
*
* Symphony/SHA;
* %Charlson(Input=SHA_In, Output=SHA_Out, Array_DX=%str(diagnosis_code), ID=patient_GID, SHA=1, ICD_ver=, SVC_DATE=SVCDATE);
*
* Symphony/SHA transposed;
* %Charlson(Input=SHA_In, Output=SHA_Out, Array_DX=%str(diagnosis_code1 - diagnosis_code#), ID=patient_GID, SHA=1, ICD_ver=, SVC_DATE=SVCDATE);
*
***************************************************************************************************************************;


	option mprint;

	%Macro Charlson(Input=, Output=, Array_DX=, ID=, SHA=, ICD_ver=, SVC_DATE=);

	  data &Output; *(keep= &id Charlson_Score CC_GRP_1-CC_GRP_18);
	    set &Input;
	      by &id;
	  
	    * Set Arrays and select initial values;
	    
	    array dx(*) &array_DX;
	    array cc_grp(17) CC_GRP_1 - CC_GRP_17;
	    
	    * 1 year survival weights (older weights, Deyo (1992));
/* 	    array weight(17) w1-w17 (10*1 2 2 2 2 3 6 6); */
	    
	    * 1 year survival weights (newer weights, Quan (2011));
	    array weight(17) w1-w17 (0 2 0 0 2 1 1 0 2 0 1 2 1 2 4 6 4);

	    * Note: only pick up one weight and comment the other weight;
	    * Reatain initial scores values until either appropiate ICD-9/10 value appears or
	    * patient unique identifier changes;
	    
	    retain CC_GRP_1 - CC_GRP_17 Charlson_Score;
	  
	    if first.&id then 
	      do;
	      
	        Charlson_Score=0;
	      
	        do i=1 to 17;
	  	        CC_GRP(i)=0;
	  	    end;   
	      
	      end;
	  
	    * Label all score values;
	    
	    label CC_GRP_1  = 'Myocardial Infarction' 
	          CC_GRP_2  = 'Congestive Heart Failure'
	          CC_GRP_3  = 'Periphral Vascular Disease'
	          CC_GRP_4  = 'Cerebrovascular Disease'
	          CC_GRP_5  = 'Dementia'
	          CC_GRP_6  = 'Chronic Pulmonary Disease'
	          CC_GRP_7  = 'Connective Tissue Disease-Rheumatic Disease'
	          CC_GRP_8  = 'Peptic Ulcer Disease'
	          CC_GRP_9  = 'Mild Liver Disease'
	          CC_GRP_10 = 'Diabetes without complications'
	          CC_GRP_11 = 'Diabetes with complications'
	          CC_GRP_12 = 'Paraplegia and Hemiplegia'
	          CC_GRP_13 = 'Renal Disease'
	          CC_GRP_14 = 'Cancer'
	          CC_GRP_15 = 'Moderate or Severe Liver Disease'
	          CC_GRP_16 = 'Metastatic Carcinoma'
	          CC_GRP_17 = 'AIDS/HIV';
	    
	    * Conditionally set all CCI component values as 1 while forking assignment 
	    * method depending on if data source is from Symphony/SHA;
	                
	      do i = 1 to dim(dx);     * for each set of diagnoses codes;
	      	
	      	* Remove . from ICD-9/10 code SHA data;
	        %if &SHA = 1 %then
	          %do;
	            DX(i) = compress(DX(i),'.');
	          %end;

	         * Myocardial Infarction WEIGHT=0 ;
	         if   DX(i) IN: ('410','412','I21','I22','I252') 
	         then CC_GRP_1 = 1;
	      
	         * Congestive Heart Failure  WEIGHT=2;
	         if  DX(i) IN: ('39891','40201','40211','40291','40401','40403',
	                        '40411','40413','40491','40493','4254' ,'4255' , '4256' ,
	                        '4257' ,'4258' ,'4259' ,'428'  ,'I099' ,'I110' ,
                            'I130' ,'I132' ,'I255' ,'I420' ,'I425' ,'I426' ,
                            'I427' ,'I428' ,'I429' ,'I43','I50', 'P290')  
	         then CC_GRP_2 = 1;
	      
	         * Periphral Vascular Disease  WEIGHT=0 ;
			 * !!! confusion with select ICD-10 coes:
	         * !!! V434;

             	%if &ICD_ver. ='9' %then %do; 
                    if DX(i) IN:  ('V434') then CC_GRP_3=1;
					%end;
	            %if %sysevalf(0<&SVC_DATE.<'01OCT2015'd) %then %do;
                    if DX(i) IN:  ('V434') then CC_GRP_3 = 1;
					%end;

	         if  DX(i) IN: ('0930','4373','440' ,'441' ,'443',
                            '4471','5571','5579',
	                        'I70' ,'I71' ,'I731','I738','I739','I771',
	                        'I790','I792','K551','K558','K559','Z958','Z959')
	         then CC_GRP_3 = 1;

			 
	      
	         * Cerebrovascular Disease WEIGHT=0;
	         if DX(i) IN: ('36234','430','431','432','433','434',
	                       '435'  ,'436','437','438','G45','G46', 
	                       'H340' ,'I6') 
	         then CC_GRP_4 = 1;
	      
	         * Dementia  WEIGHT=2 ;
	         if DX(i) IN: ('290','2941','3312','F00','F01',
	                       'F02','F03', 'F051', 'G30' ,'G311') 
	         then CC_GRP_5 = 1;
	      
	         * Chronic Pulmonary Disease WEIGHT=1 ;
	         if  DX(i) IN:('4168','4169','49' ,'500' ,'501' ,'502' ,
	                       '503' ,'504' ,'505','5064','5081','5088',
	                       'I278','I279','J40','J41','J42','J43','J44','J45','J46','J47',
                           'J60' ,'J61' ,'J62' ,'J63' ,'J64' ,'J65','J66' ,'J67' ,'J684',
	                       'J701','J703') 
	         then CC_GRP_6 = 1;
	      
	         * Connective Tissue Disease-Rheumatic Disease WEIGHT=1;
	         if  DX(i) IN: ('4465','7100','7101','7102','7103','7104',
	                        '7140','7141','7142','7148','725' ,'M05' ,
	                        'M06' ,'M315','M32' ,'M33' ,'M34' ,'M351',
	                        'M353','M360')
	         then CC_GRP_7 = 1;
	      
	         * Peptic Ulcer Disease  WEIGHT=0;
	         if   DX(i) IN: ('531','532','533','534','K25','K26','K27','K28')
	         then CC_GRP_8 = 1;
	      
	         * Mild Liver Disease  WEIGHT=2;
			 * !!! confusion with select ICD-10 coes:
	         * !!! V427;

             	%if &ICD_ver. ='9' %then %do; 
                    if DX(i) IN:  ('V427') then CC_GRP_9=1;
					%end;
	            %if %sysevalf(0<&SVC_DATE.<'01OCT2015'd) %then %do;
                    if DX(i) IN:  ('V427') then CC_GRP_9 = 1;
					%end;

	         if  DX(i) IN: ('07022','07023','07032','07033','07044','07054',
	                        '0706' ,'0709' ,'570'  ,'571'  ,'5733' ,'5734' ,
	                        '5738' ,'5739' ,'B18'  ,'K700' ,'K701' ,
	                        'K702' ,'K703' ,'K709' ,'K713' ,'K714' ,'K715' ,
	                        'K717' ,'K73'  ,'K74'  ,'K760' ,'K762' ,'K763' ,
	                        'K764' ,'K768' ,'K769' ,'Z944')   
	         then CC_GRP_9 = 1;
	      
	         * Diabetes without complications   WEIGHT=0;
	         if  DX(i) IN: ('2500','2501','2502','2503','2508','2509','E100',
	                        'E101','E106','E108','E109','E110','E111',
	                        'E116','E118','E119','E120','E121','E126','E128','E129',
	                        'E130','E131','E136','E138','E139',
	                        'E140','E141','E146','E148','E149')
	         then CC_GRP_10 = 1;
	      
	         * Diabetes with complications  WEIGHT=1;
	         if   DX(i) IN: ('2504','2505','2506','2507','E102','E103',
	                         'E104','E105','E107','E112','E113','E114','E115','E117',
							 'E122','E123','E124','E125','E127',
	                         'E132','E133','E134','E135','E137',
							 'E142','E143','E144','E145','E147')           
	         then CC_GRP_11 = 1;
	      
	         * Paraplegia and Hemiplegia  WEIGHT=2;
	         if  DX(i) IN: ('3341','342' ,'343' ,'3440','3441','3442',
	                        '3443','3444','3445','3446','3449','G041',
	                        'G114','G801','G802','G81' ,'G82' ,'G830',
	                        'G831','G832','G833','G834','G839')
	         then CC_GRP_12 = 1; 
	      
	         * Renal Disease WEIGHT=1;
	         * !!! Note that following ICD-9 codes have be searched specifically to avoid 
	         * !!! confusion with select ICD-10 coes:
	         * !!! V420, V451 and V56;
			 	%if &ICD_ver. ='9' %then %do; 
                    if DX(i) IN:  ('V420','V451','V56') then CC_GRP_13=1;
					%end;
	            %if %sysevalf(0<&SVC_DATE.<'01OCT2015'd) %then %do;
                    if DX(i) IN:  ('V420','V451','V56') then CC_GRP_13 = 1;
					%end;
	        
			   
	         if  DX(i) IN: ('40301','40311','40391','40402','40403','40412',
	                        '40413','40492','40493','582'  ,'5830' ,'5831' ,
	                        '5832' ,'5833' ,'5834' ,'5835' ,'5836' ,'5837' ,
	                        '585'  ,'586'  ,'5880' ,'I120' ,'I131' ,'N032' ,
	                        'N033' ,'N034' ,'N035' ,'N036' ,'N037' ,'N052' ,
	                        'N053' ,'N054' ,'N055' ,'N056' ,'N057' ,'N18'  ,
	                        'N19'  ,'N250' ,'Z490' ,'Z491','Z492','Z940','Z992') then CC_GRP_13=1;

			
	     
	         * Cancer  WEIGHT=2;   
	         if  DX(i) IN: ('14' ,'15' ,'16'  ,'170','171','172',
	                        '174','175','176' ,'177', '178', '179','18' ,'190',
	                        '191','192','193' ,'194','195','200',
	                        '201','202','203' ,'204','205','206',
	                        '207','208','2386','C0' ,'C1' ,'C20','C21','C22','C23','C24','C25','C26',
	                        'C30','C31','C32','C33','C34','C37','C38','C39','C40','C41' ,'C43','C45','C46',
	                        'C47','C48','C49' ,'C50','C51','C52','C53','C54','C55','C56','C57','C58','C6' ,'C70',
	                        'C71','C72','C73' ,'C74','C75','C76',
	                        'C81' ,'C82','C83','C84','C85','C88','C90','C91','C92','C93','C94','C95','C96','C97')
	         then CC_GRP_14 = 1;
	      
	         * Moderate or Severe Liver Disease  WEIGHT=4 ;
	         if   DX(i) IN: ('4560','4561','4562','5722','5723','5724','5725','5726','5727',
	                         '5728','I850','I859','I864','I982','K704','K711','K721',
	                         'K729','K765','K766','K767')
	         then CC_GRP_15 = 1;
	         
	         * Metastatic Carcinoma  WEIGHT=6 ;
	         if   DX(i) IN: ('196','197','198','199',
	                         'C77','C78','C79','C80') 
	         then CC_GRP_16 = 1;
	      
	         * AIDS WEIGHT=4;
	         if   DX(i) IN: ('042','043','044','B20','B21','B22','B24') 
	         then CC_GRP_17 = 1;
	      
	      end;
	       
	    if last.&id;  
	    
	    * !!! The following step may be an option depending on
	    * !!! the research objective.

	    * Make mild and mod/severe liver Dx mutually exclusive;
	    * if CC_GRP_9 = 1 and CC_GRP_15=0 then CC_GRP_9 =1;
	    * else CC_GRP_9 = 0;
	    
	    * Make diabetes Dx with and without complications mutually exclusive;
	    * if CC_GRP_10 = 1 and CC_GRP_11=0 then CC_GRP_10 =1;
	    * else CC_GRP_10 = 0;
	  
	    * Add the scores based on weights;
	    * !!! Moderate weakness of this formula is not taking into account age !!!;
	     
	    do i=1 to 17;
	       Charlson_Score=Charlson_Score+weight(i)*cc_grp(i);
	    end;
	    
	    output;
	 
	  run;    
	  
	%mend;



