/*
 * Ce fichier de script de scoring fait référence à un ou plusieurs Analytic stores de la caslib "Models".
 * Ce fichier de script de scoring fait référence aux tables d'Analytic store suivantes :
 *   _3KYT871TMKLWHQ2XWJP83Y6QO_ast
 */
data sasep.out;
   dcl package score _3KYT871TMKLWHQ2XWJP83Y6QO();
   dcl double "P_prime" having label n'Prédit : prime';
   dcl nchar(4) "_WARN_" having label n'Avertissements';
   dcl double EM_PREDICTION;
   varlist allvars [_all_];
 
    
   method init();
      _3KYT871TMKLWHQ2XWJP83Y6QO.setvars(allvars);
      _3KYT871TMKLWHQ2XWJP83Y6QO.setkey(n'A22A7A2FE1B5B5E68C0CEBA4CC9DCD7414B7210B');
   end;
    
   method post_3KYT871TMKLWHQ2XWJP83Y6QO();
      dcl double _P_;
       
      if "P_PRIME" = . then "P_PRIME" = 91.718250383;
      EM_PREDICTION = "P_PRIME";
    
   end;
    
 
   method run();
      set SASEP.IN;
      _3KYT871TMKLWHQ2XWJP83Y6QO.scoreRecord();
      post_3KYT871TMKLWHQ2XWJP83Y6QO();
   end;
 
   method term();
   end;
 
enddata;
