libname act "C:\Users\zazou\Desktop\projet_actuariat";

/*Importatiion des feuilles de la base de données*/
/* Création d'une macro pour l'importation des données */

options msglevel=i;

%macro imp;
%do i=2016 %to 2020;
proc import datafile="C:\Users\zazou\Desktop\projet_actuariat\BASE_Projet_2023.xls" 
out=act.data_&i
dbms=xls replace;
sheet="DATA_&i";
getnames=yes; 
run;
%end;
%mend;

%imp;

/*création de la variable annee dans chaque base annuelle*/

%macro annee;
%do i=2016 %to 2020;
data act.data_&i;
set act.data_&i;
ANNEE = &i;
run;
%end;
%mend;

%annee;

/*création de la base unique par fusion des bases annuelles*/
data act.data_merge;
set act.data_2016
act.data_2017
act.data_2018
act.data_2019
act.data_2020;
run; 

/*Suppression des éventuels doublons*/

proc sort data=act.data_merge nodupkey dupout = act.data_merge_1;
by _all_;
run;

/*On remplace les valeurs non renseignées ou mal renseignées par le vide. 
	Elles seront considérées comme des valeurs manquantes et traitées comme tel par la suite.*/
data act.data_merge;
set act.data_merge;
array vars _char_;
do i=1 to dim(vars);
if vars{i} = "INCONNU" | 
	vars{i} = "INCONNUE" | 
	vars{i} = "0 ET AUTRES" |
	vars{i} = "NON CLASSÃ´" |
	vars{i} = "NON PE044"
then vars{i} = "";
end;
drop i;
run;


/*recodification des variables*/

data act.data_merge2;
	length CSP $30.;
	set act.data_merge (rename=(CSP=csp1));
	if csp1=1 or 10<=csp1<=19 then CSP='Agriculteur';
	if csp1=2 or 20<=csp1<=29 then CSP='Artisan';
	if csp1=3 or 30<=csp1<=39 then CSP='Cadre';
	if csp1=4 or 40<=csp1<=49 then CSP='Profession Intermediaire';
	if csp1=5 or 50<=csp1<=59 then CSP='Employé';
	if csp1=6 or 60<=csp1<=69 then CSP='Ouvrier';
	if csp1=7 or 70<=csp1<=79 then CSP='Retraité';
	if csp1=8 or 80<=csp1<=89 then CSP='Sans activité professionnelle';
	if csp1 in (0,9,91) then CSP='';
	format CSP $30.;
	drop csp1;
	run; 


	data act.data_merge2;
	set act.data_merge2;
	if K8000="N" then K8000="0";
	if K8000="O" then K8000="1";
	if agecond in ("61-65 ANS","66-70 ANS") then agecond="61-70 ANS";
	*if sexe="FEMME" then sexe="F";
	*if sexe="HOMME" then sexe="H";
	*if sexe="PERSONNE MORALE" then sexe="PM";
run;

data act.data_merge2;
length ACV $7.;
	set act.data_merge2 (rename=(ACV=ACV1));
	if ACV1 in ('< 1 AN','1 AN','2 ANS','3 ANS','4 ANS') then ACV='0-4 ans';
	if ACV1 in ('5 ANS','6-7 ANS','8-9 ANS') then ACV='5-9 ans';
	if ACV1='>10 ANS' then ACV='>10 ANS';
	drop ACV1;
run;


/*Calcul du nombre de sinistres, du cout total de sinsitre par contrat*/

proc sql;
	create table Data1
	as select *, count(numcnt) as Nb, sum(chargetot) as SumCharges, mean(nbap) as freq_moy
	from act.data_merge2
	group by numcnt, ANNEE ;
	quit;

/* Calcul du coût moyen par sinistre */
proc sql;
	create table act.data_merge2
	as select * , (sumcharges/Nb) as CM
	from Data1
	order by numcnt, ANNEE;
quit;

/*On reclasse la variable Nb*/

	data act.data_merge2;
	set act.data_merge2;
	rename
	Nb= Nb_sinistres ;
	run;

/* CALCUL DE LA PRIME BRUTE ET LA COTISATION PURE*/
data act.data_merge2;
set act.data_merge2;
prime= nbap*CM;
cotisation_pure= (nbap*(1.05))*CM;
run;


/* Regroupons les statuts en variable biniaire*/
data act.data_merge2;
length statut $20.;
	set act.data_merge2 (rename=(statut=statut1));
	if statut1 in ("CELIBATAIRE","DIVORCE","VEUF") then statut=0;
	if statut1 in ("MARIE","CONCUBIN") then statut=1;
	drop statut1;
run;


/* STATISTIQUES DESCRIPTIVES SOMMAIRES */

/*statistiques descriptives de base des différentes variables*/ 

proc freq data = act.data_merge2;
tables annee permis ACV AGECOND PERMIS CSP CRM SEGM VITMAX CLAPRIX prime/ norow nocol nopercent nocum
plots = freqplot ;
run;

proc freq data = act.data_merge2;
tables K8000 STATUT USAGE ENE SEXE GARAGE SEGM CAR ALI / norow nocol nopercent nocum;
run;

proc means data= act.Data_merge2 ;
var CHARGETOT;
run;

%macro piechart(var);
proc gchart data = act.data_merge2;
pie &var / type = percent ;
run;
%mend;

%piechart (sexe);
%piechart (K8000);
%piechart (CSP);

run;

/*graphiques boxplot pour voir la distribution de la charge totale puis, du nombre de sinistres par rapport aux autres variables 
	afin d'avoir des intuitions sur les variables qui déterminent le nombre et la charge totale des sinistres*/
%macro boxplot(var1, var2);
proc sgplot data=act.Data_merge2;
vbox &var1 / group = &var2;
run;
%mend;

%boxplot(chargetot, sexe); /* charge totale de sinistre en fonction du sexe du conducteur */
%boxplot(Nb_sinistres, sexe); /* nombre de sinistre en fonction du sexe du conducteur */
%boxplot(chargetot, K8000);
%boxplot(Nb_sinistres, K8000);
%boxplot(chargetot, statut);
%boxplot(Nb_sinistres, statut);
%boxplot(chargetot, usage);
%boxplot(Nb_sinistres, usage);
%boxplot(chargetot, ene);
%boxplot(Nb_sinistres, ene);
%boxplot(chargetot, acv);
%boxplot(Nb_sinistres, acv);
%boxplot(chargetot, agecond);
%boxplot(Nb_sinistres, agecond);
%boxplot(chargetot, garage);
%boxplot(Nb_sinistres, garage);
%boxplot(chargetot, ali);
%boxplot(Nb_sinistres, ali);
%boxplot(chargetot, car);
%boxplot(Nb_sinistres, car);

/* Etude des valeurs aberrantes */
/* Variables numériques */
%let varnumec=chargetot CM freq_moy;

/* identification des valeurs aberantes pour les variables numeriques*/
%macro GPLOT(varnumec);  
	proc  sgplot  data=act.Data_merge2; 
	      vbox  &varnumec/OUTLIERATTRS=(SYMBOL=circle color=blue size=10);
	run;
%MEND;
%GPLOT(chargetot)%GPLOT(cm)%GPLOT(freq_moy)

/*imputation des valeurs manquantes par le mode*/

%macro replace(var=agecond);
proc sql noprint ;
select &var into:mode&var
from (select &var, count(&var) as count
from act.data_merge2
group by &var)
having count=max(Count);
quit;
data act.data_merge2;
set act.data_merge2;
  if &var = '' then &var. = "&&mode&var";
else &var. = &var;
run;
%mend replace;
options mlogic mprint symbolgen;
%replace;
%replace(var=CSP);
%replace(var=statut);
%replace(var=PERMIS);
%replace(var=SEGM);
%replace(var=ali);
%replace(var=vitmax);
%replace(var=car);
%replace(var=USAGE);
%replace(var=ENE);
%replace(var=ACV);
%replace(var=GARAGE);
%replace(var=CLAPRIX);



/*suppression des valeurs aberrantes*/

data act.baseautomob;
	set act.data_merge2 ;
	if CHARGETOT > 2500 then delete;
run;
* 4 individus ont été supprimés;

/*Modèle GLM pour le calcul des primes*/

/*La régression logistique nous crée deux variables F_inci qui
correspond à la vrai affecctation de l'individu et I-inci qui
correspond à a prédiction de a régression*/

/* Regression linéaire*/
*------------------------------------------------------------*;
* Macro Variables for input, output data and files;
  %let dm_datalib =;
  %let dm_lib     = WORK;
  %let dm_folder  = %sysfunc(pathname(work));
*------------------------------------------------------------*;

*------------------------------------------------------------*;
  * Training for linearreg;
*------------------------------------------------------------*;
*------------------------------------------------------------*;
  * Initializing Variable Macros;
*------------------------------------------------------------*;
%macro dm_unary_input;
%mend dm_unary_input;
%global dm_num_unary_input;
%let dm_num_unary_input = 0;
%macro dm_interval_input;
   'CHARGETOT'n 'CM'n 'NBAP'n
%mend dm_interval_input;
%global dm_num_interval_input;
%let dm_num_interval_input = 3 ;
%macro dm_binary_input;
%mend dm_binary_input;
%global dm_num_binary_input;
%let dm_num_binary_input = 0;
%macro dm_nominal_input;
   'ANNEE'n 'CRM'n 'Nb_sinistres'n
%mend dm_nominal_input;
%global dm_num_nominal_input;
%let dm_num_nominal_input = 3 ;
%macro dm_ordinal_input;
%mend dm_ordinal_input;
%global dm_num_ordinal_input;
%let dm_num_ordinal_input = 0;
%macro dm_class_input;
   'ANNEE'n 'CRM'n 'Nb_sinistres'n
%mend dm_class_input;
%global dm_num_class_input;
%let dm_num_class_input = 3 ;
%macro dm_segment;
%mend dm_segment;
%global dm_num_segment;
%let dm_num_segment = 0;
%macro dm_id;
%mend dm_id;
%global dm_num_id;
%let dm_num_id = 0;
%macro dm_text;
%mend dm_text;
%global dm_num_text;
%let dm_num_text = 0;
%macro dm_strat_vars;
%mend dm_strat_vars;
%global dm_num_strat_vars;
%let dm_num_strat_vars = 0;
*------------------------------------------------------------*;
  * Component Code;
*------------------------------------------------------------*;
proc regselect data=&dm_datalib..'_input_6CMB8NZ8EUS8ZU1U29LO9634R'n;
  partition rolevar='_PartInd_'n (TRAIN='1' VALIDATE='0' TEST='2');
  class
     %dm_class_input
     /
  ;
  model 'prime'n=
     %dm_interval_input
     %dm_class_input
     / VIF 
     ;
  selection method=STEPWISE( select=SBC stop=SBC slEntry=0.05 slStay=0.05 Hierarchy=NONE choose=SBC );
  ods output ModelInfo = DMLIB.PredNameTable
     SelectionSummary = &dm_lib..Selection(drop=Control)
     ParameterEstimates   = &dm_lib..ParamEstsA
     FitStatistics        = &dm_lib..OutFit
  ;
  code file="&dm_file_scorecode." labelid=30478170;
run;


/*GLM*/

*------------------------------------------------------------*;
* Macro Variables for input, output data and files;
  %let dm_datalib =;
  %let dm_lib     = WORK;
  %let dm_folder  = %sysfunc(pathname(work));
*------------------------------------------------------------*;

*------------------------------------------------------------*;
  * Training for linearreg;
*------------------------------------------------------------*;
*------------------------------------------------------------*;
  * Initializing Variable Macros;
*------------------------------------------------------------*;
%macro dm_unary_input;
%mend dm_unary_input;
%global dm_num_unary_input;
%let dm_num_unary_input = 0;
%macro dm_interval_input;
   'CHARGETOT'n 'CM'n 'NBAP'n
%mend dm_interval_input;
%global dm_num_interval_input;
%let dm_num_interval_input = 3 ;
%macro dm_binary_input;
%mend dm_binary_input;
%global dm_num_binary_input;
%let dm_num_binary_input = 0;
%macro dm_nominal_input;
   'ANNEE'n 'CRM'n 'Nb_sinistres'n
%mend dm_nominal_input;
%global dm_num_nominal_input;
%let dm_num_nominal_input = 3 ;
%macro dm_ordinal_input;
%mend dm_ordinal_input;
%global dm_num_ordinal_input;
%let dm_num_ordinal_input = 0;
%macro dm_class_input;
   'ANNEE'n 'CRM'n 'Nb_sinistres'n
%mend dm_class_input;
%global dm_num_class_input;
%let dm_num_class_input = 3 ;
%macro dm_segment;
%mend dm_segment;
%global dm_num_segment;
%let dm_num_segment = 0;
%macro dm_id;
%mend dm_id;
%global dm_num_id;
%let dm_num_id = 0;
%macro dm_text;
%mend dm_text;
%global dm_num_text;
%let dm_num_text = 0;
%macro dm_strat_vars;
%mend dm_strat_vars;
%global dm_num_strat_vars;
%let dm_num_strat_vars = 0;
*------------------------------------------------------------*;
  * Component Code;
*------------------------------------------------------------*;
proc regselect data=&dm_datalib..'DM_6CMB8NZ8EUS8ZU1U29LO9634R'n;
  partition rolevar='_PartInd_'n (TRAIN='1' VALIDATE='0' TEST='2');
  class
     %dm_class_input
     /
  ;
  model 'prime'n=
     %dm_interval_input
     %dm_class_input
     / VIF 
     ;
  selection method=STEPWISE( select=SBC stop=SBC slEntry=0.05 slStay=0.05 Hierarchy=NONE choose=SBC );
  ods output ModelInfo = DMLIB.PredNameTable
     SelectionSummary = &dm_lib..Selection(drop=Control)
     ParameterEstimates   = &dm_lib..ParamEstsA
     FitStatistics        = &dm_lib..OutFit
  ;
  code file="&dm_file_scorecode." labelid=30478170;
run;


/*ARBRE DE DECISION*/

*------------------------------------------------------------*;
* Macro Variables for input, output data and files;
  %let dm_datalib =;
  %let dm_lib     = WORK;
  %let dm_folder  = %sysfunc(pathname(work));
*------------------------------------------------------------*;

*------------------------------------------------------------*;
  * Training for tree;
*------------------------------------------------------------*;
*------------------------------------------------------------*;
  * Initializing Variable Macros;
*------------------------------------------------------------*;
%macro dm_unary_input;
%mend dm_unary_input;
%global dm_num_unary_input;
%let dm_num_unary_input = 0;
%macro dm_interval_input;
   'CHARGETOT'n 'CM'n 'NBAP'n
%mend dm_interval_input;
%global dm_num_interval_input;
%let dm_num_interval_input = 3 ;
%macro dm_binary_input;
%mend dm_binary_input;
%global dm_num_binary_input;
%let dm_num_binary_input = 0;
%macro dm_nominal_input;
   'ANNEE'n 'CRM'n 'Nb_sinistres'n
%mend dm_nominal_input;
%global dm_num_nominal_input;
%let dm_num_nominal_input = 3 ;
%macro dm_ordinal_input;
%mend dm_ordinal_input;
%global dm_num_ordinal_input;
%let dm_num_ordinal_input = 0;
%macro dm_class_input;
   'ANNEE'n 'CRM'n 'Nb_sinistres'n
%mend dm_class_input;
%global dm_num_class_input;
%let dm_num_class_input = 3 ;
%macro dm_segment;
%mend dm_segment;
%global dm_num_segment;
%let dm_num_segment = 0;
%macro dm_id;
%mend dm_id;
%global dm_num_id;
%let dm_num_id = 0;
%macro dm_text;
%mend dm_text;
%global dm_num_text;
%let dm_num_text = 0;
%macro dm_strat_vars;
%mend dm_strat_vars;
%global dm_num_strat_vars;
%let dm_num_strat_vars = 0;
*------------------------------------------------------------*;
  * Component Code;
*------------------------------------------------------------*;
proc treesplit data=&dm_datalib..'_input_BB94YP8LTII9QUMYYCCRT367G'n(&dm_data_caslib)
     maxdepth=10 numbin=50 minleafsize=5
     nsurrogates=0 maxbranch=2 assignmissing=USEINSEARCH binmethod=QUANTILE
     minuseinsearch=1
     pruningtable
     outmodel=&dm_datalib.._BB94YP8LTII9QUMYYCCRT367G_model treeplot printtarget;
  grow VARIANCE
  ;
  target 'prime'n / level=interval;
  input %dm_interval_input / level=interval;
  input %dm_binary_input %dm_nominal_input %dm_ordinal_input %dm_unary_input / level=nominal;
  partition rolevar='_PartInd_'n (TRAIN='1' VALIDATE='0' TEST='2');
  prune costcomplexity;
  code file="&dm_file_scorecode." nocomppgm labelid=62778285;
  ods output
     CostComplexity = &dm_lib..pruning
     VariableImportance = &dm_lib..varimportance TreePlotTable = &dm_lib..treeplot TreePerformance = &dm_lib..TreePerf
     PredName = &dm_lib..PredProbName
  ;
  ods exclude treeplottable OutputCasTables;
run;

/* FORET ALEATOIRE*/

*------------------------------------------------------------*;
* Macro Variables for input, output data and files;
  %let dm_datalib =;
  %let dm_lib     = WORK;
  %let dm_folder  = %sysfunc(pathname(work));
*------------------------------------------------------------*;

*------------------------------------------------------------*;
  * Training for forest;
*------------------------------------------------------------*;
*------------------------------------------------------------*;
  * Initializing Variable Macros;
*------------------------------------------------------------*;
%macro dm_unary_input;
%mend dm_unary_input;
%global dm_num_unary_input;
%let dm_num_unary_input = 0;
%macro dm_interval_input;
   'CHARGETOT'n 'CM'n 'NBAP'n
%mend dm_interval_input;
%global dm_num_interval_input;
%let dm_num_interval_input = 3 ;
%macro dm_binary_input;
%mend dm_binary_input;
%global dm_num_binary_input;
%let dm_num_binary_input = 0;
%macro dm_nominal_input;
   'ANNEE'n 'CRM'n 'Nb_sinistres'n
%mend dm_nominal_input;
%global dm_num_nominal_input;
%let dm_num_nominal_input = 3 ;
%macro dm_ordinal_input;
%mend dm_ordinal_input;
%global dm_num_ordinal_input;
%let dm_num_ordinal_input = 0;
%macro dm_class_input;
   'ANNEE'n 'CRM'n 'Nb_sinistres'n
%mend dm_class_input;
%global dm_num_class_input;
%let dm_num_class_input = 3 ;
%macro dm_segment;
%mend dm_segment;
%global dm_num_segment;
%let dm_num_segment = 0;
%macro dm_id;
%mend dm_id;
%global dm_num_id;
%let dm_num_id = 0;
%macro dm_text;
%mend dm_text;
%global dm_num_text;
%let dm_num_text = 0;
%macro dm_strat_vars;
%mend dm_strat_vars;
%global dm_num_strat_vars;
%let dm_num_strat_vars = 0;
*------------------------------------------------------------*;
  * Component Code;
*------------------------------------------------------------*;
proc forest data=&dm_datalib..'_input_2M0YYFSVYWI01PPA5QK48857M'n(&dm_data_caslib)
     seed=12345 loh=0 binmethod=QUANTILE maxbranch=2 
     assignmissing=USEINSEARCH minuseinsearch=1
     ntrees=100
     maxdepth=20
     inbagfraction=0.6
     minleafsize=5
     numbin=50
     printtarget
  ;
  partition rolevar='_PartInd_'n (TRAIN='1' VALIDATE='0' TEST='2');
  target 'prime'n / level=interval;
  input %dm_interval_input / level=interval;
  input %dm_binary_input %dm_nominal_input %dm_ordinal_input %dm_unary_input / level=nominal;
  grow VARIANCE;
  savestate rstore=&dm_datalib.._2M0YYFSVYWI01PPA5QK48857M_ast;
  ODS output
     VariableImportance = &dm_lib..varimportance  FitStatistics = &dm_data_outfit
     PredName = &dm_lib..PredProbName
  ;
run;

/* RESEAU NEURONAL*/
*------------------------------------------------------------*;
* Macro Variables for input, output data and files;
  %let dm_datalib =;
  %let dm_lib     = WORK;
  %let dm_folder  = %sysfunc(pathname(work));

*------------------------------------------------------------*;
  * Training for neural;
*------------------------------------------------------------*;
*------------------------------------------------------------*;
  * Initializing Variable Macros;
*------------------------------------------------------------*;
%macro dm_unary_input;
%mend dm_unary_input;
%global dm_num_unary_input;
%let dm_num_unary_input = 0;
%macro dm_interval_input;
   'CHARGETOT'n 'CM'n 'NBAP'n
%mend dm_interval_input;
%global dm_num_interval_input;
%let dm_num_interval_input = 3 ;
%macro dm_binary_input;
%mend dm_binary_input;
%global dm_num_binary_input;
%let dm_num_binary_input = 0;
%macro dm_nominal_input;
   'ANNEE'n 'CRM'n 'Nb_sinistres'n
%mend dm_nominal_input;
%global dm_num_nominal_input;
%let dm_num_nominal_input = 3 ;
%macro dm_ordinal_input;
%mend dm_ordinal_input;
%global dm_num_ordinal_input;
%let dm_num_ordinal_input = 0;
%macro dm_class_input;
   'ANNEE'n 'CRM'n 'Nb_sinistres'n
%mend dm_class_input;
%global dm_num_class_input;
%let dm_num_class_input = 3 ;
%macro dm_segment;
%mend dm_segment;
%global dm_num_segment;
%let dm_num_segment = 0;
%macro dm_id;
%mend dm_id;
%global dm_num_id;
%let dm_num_id = 0;
%macro dm_text;
%mend dm_text;
%global dm_num_text;
%let dm_num_text = 0;
%macro dm_strat_vars;
%mend dm_strat_vars;
%global dm_num_strat_vars;
%let dm_num_strat_vars = 0;
*------------------------------------------------------------*;
  * Component Code;
*------------------------------------------------------------*;
proc nnet data=&dm_datalib..'_input_2S2DK39C92D898SR8PJCRUUPU'n(&dm_data_caslib)
     printtarget
     targetstd=MIDRANGE
     standardize=MIDRANGE;
  input %dm_interval_input / level=interval;
  input 
     %dm_class_input
     / level=nominal;
  target 'prime'n / level=interval
     act=IDENTITY
     error=NORMAL;
  partition rolevar='_PartInd_'n (TRAIN='1' VALIDATE='0' TEST='2');
  architecture MLP
  ;
  hidden 50 / act=TANH;
  train outmodel=&dm_datalib.._2S2DK39C92D898SR8PJCRUUPU_model seed=12345 numtries=1
     stagnation=5 validgoal=0
  ;
  optimization algorithm=LBFGS maxiters=300 
     regl2=0.1
  ;
  code file="&dm_file_scorecode." NOCOMPPGM labelid=81789516;
  ods output ModelInfo=&dm_lib..modelinfo
     OptIterHistory=&dm_lib..iterhist(drop=l1norm l2norm maxnorm stepsize)
     PredName=&dm_lib..PredProbName
  ;
run;
quit;

/* GRADIEN BOOSTING*/
*------------------------------------------------------------*;
* Macro Variables for input, output data and files;
  %let dm_datalib =;
  %let dm_lib     = WORK;
  %let dm_folder  = %sysfunc(pathname(work));
*------------------------------------------------------------*;

  * Training for gradboost;
*------------------------------------------------------------*;
*------------------------------------------------------------*;
  * Initializing Variable Macros;
*------------------------------------------------------------*;
%macro dm_unary_input;
%mend dm_unary_input;
%global dm_num_unary_input;
%let dm_num_unary_input = 0;
%macro dm_interval_input;
   'CHARGETOT'n 'CM'n 'NBAP'n
%mend dm_interval_input;
%global dm_num_interval_input;
%let dm_num_interval_input = 3 ;
%macro dm_binary_input;
%mend dm_binary_input;
%global dm_num_binary_input;
%let dm_num_binary_input = 0;
%macro dm_nominal_input;
   'ANNEE'n 'CRM'n 'Nb_sinistres'n
%mend dm_nominal_input;
%global dm_num_nominal_input;
%let dm_num_nominal_input = 3 ;
%macro dm_ordinal_input;
%mend dm_ordinal_input;
%global dm_num_ordinal_input;
%let dm_num_ordinal_input = 0;
%macro dm_class_input;
   'ANNEE'n 'CRM'n 'Nb_sinistres'n
%mend dm_class_input;
%global dm_num_class_input;
%let dm_num_class_input = 3 ;
%macro dm_segment;
%mend dm_segment;
%global dm_num_segment;
%let dm_num_segment = 0;
%macro dm_id;
%mend dm_id;
%global dm_num_id;
%let dm_num_id = 0;
%macro dm_text;
%mend dm_text;
%global dm_num_text;
%let dm_num_text = 0;
%macro dm_strat_vars;
%mend dm_strat_vars;
%global dm_num_strat_vars;
%let dm_num_strat_vars = 0;
*------------------------------------------------------------*;
  * Component Code;
*------------------------------------------------------------*;
proc gradboost data=&dm_datalib..'_input_3KYT871TMKLWHQ2XWJP83Y6QO'n(&dm_data_caslib)
     earlystop(tolerance=0 stagnation=5 minimum=NO )
     binmethod=QUANTILE
     maxbranch=2
     assignmissing=USEINSEARCH minuseinsearch=1
     ntrees=100 learningrate=0.1 samplingrate=0.5 lasso=0 ridge=1 maxdepth=4 numBin=50 minleafsize=5
     seed=12345
     printtarget
  ;
  partition rolevar='_PartInd_'n (TRAIN='1' VALIDATE='0' TEST='2');
  target 'prime'n / level=interval;
  input %dm_interval_input / level=interval;
  input %dm_binary_input %dm_nominal_input %dm_ordinal_input %dm_unary_input  / level=nominal;
  ods output
     VariableImportance   = &dm_lib..varimportance
     Fitstatistics        = &dm_data_outfit
     PredName = &dm_lib..PredProbName
  ;
  savestate rstore=&dm_datalib.._3KYT871TMKLWHQ2XWJP83Y6QO_ast;
run;

proc print data=
/*Construction de la matrice de confusion*/
data p2.test_score;
set p2.test_score;
label F_inci="Vraie Classe"
I_inci="Classe Prédite"
;
run;


proc freq data=p2.test_score;
tables F_inci*I_inci;
title "Matrice de confusion régression logistique";
run;
proc print data =p2.test_score; run;



/*On choisit comme modèle la régression logistique*/


/*----------------------------------------*/
/* Scoring */
/*----------------------------------------*/
/* Calcul du score sur l'échantillon test */
data p2.test_score ;
set p2.test_score;
Score= log(P_Oui/(1-P_Oui));
run;
proc sort data=p2.test_score;
by descending Score;
run;
proc print data=p2.test_score;
title "Score sur échantillon test";
run;
/* Construction d'une grille de score allant de 0 à 100.*/
data p2.test_score;
set p2.test_score;
grille100 = round(100*(Score+5.57940)/(6.65971+5.57940),0.01);
Score100 = round(100*(Score+5.57940)/(6.65971+5.57940),0.01);
run;
proc print data=p2.test_score;
title "Score sur sur une grille de 0 à 100";
run;
/* Decoupage du score*/
proc rank data=p2.test_score groups=10 out=p2.rang;
var Grille100;
run;


proc means data=p2.rang N min max maxdec=10;
class grille100;
var Score100;
run;


proc freq data=p2.rang ;
tables grille100*inci / nocol nopercent nocum ;
run;
/*on a max=0.9987201 près de 1 */
/**/

proc means data =p2.rang;
var P_Oui;
run;
 proc print data=p2.rang;
 run;
data p2.rang;
length ClassScore $15.;
set p2.rang;
if P_Oui < 0.333 then ClassScore = "Incident faible";
if 0.333 < P_Oui =< 0.666 then ClassScore = "Incident moyen";
if P_Oui > 0.666 then ClassScore = "Incident élevé";
run;
proc gchart data = p2.rang;
vbar ClassScore;
title " Histogramme des Classe de Score";
run;


/**************** Fin de programme*********************/

