%% ========================================================================
%  PROGETTO D'ESAME: PARCHEGGIO SMART EV - SCENARIO 5 - GIORNATA NUVOLOSA
%  File: parametri_iniziali.m (Con Sistema di Accumulo Elettrochimico BESS)
%  ========================================================================
clc;
fprintf('Caricamento parametri: SCENARIO 5 - GIORNATA NUVOLOSA (CON BESS)...\n');

%% 1. PARAMETRI TEMPORALI DI SIMULAZIONE
sim_time = 86400;           % Durata totale simulazione: 86400 s (24 ore)
Ts_chart = 1;               % Passo di campionamento discreto: 1 secondo

%% 2. PARAMETRI COLONNINE DI RICARICA E VINCOLO RETE
N_colonnine      = 4;       % Numero totale di colonnine nel parcheggio
P_chg_nominale   = 7.4;     % Potenza nominale singola colonnina [kW]
E_richiesta      = 15.0;    % Energia richiesta da ogni auto per carica completa [kWh]
P_grid_max       = 22.0;    % Limite massimo prelievo contrattuale da rete [kW]
N_max_simultanee = floor(P_grid_max / P_chg_nominale); % Max 2 colonnine (14.8 kW <= 22 kW)

%% 3. PARAMETRI IMPIANTO FOTOVOLTAICO (PV) - CONDIZIONE NUVOLOSA
P_pv_peak        = 3.0;     % Potenza di picco ridotta per irraggiamento coperto [kWp]

%% 4. PARAMETRI SISTEMA DI ACCUMULO (BESS - Battery Energy Storage System)
% Standard tecnici: CEI 0-21 (connessione BT), CEI EN 62619 (sicurezza LFP), CEI EN 62933
E_batt_max   = 50.0;  % Capacita nominale pacco batteria [kWh] (125 Ah @ 400 V = 125.000 mAh)
SoC_min      = 20.0;  % Soglia minima di riserva salvavita [%] (10 kWh di riserva sicurezza)
SoC_max      = 100.0; % Soglia massima di carica [%] (50 kWh)
SoC_iniziale = 100.0; % Stato di carica iniziale a t=0 (ore 00:00) [%]

%% 5. CODIFICA STATI STATEFLOW
STATE_FREE       = 0;       % 0 = Colonnina Libera (Inattiva)
STATE_WAITING    = 1;       % 1 = In Attesa di autorizzazione dal gestore centrale (FIFO)
STATE_CHARGING   = 2;       % 2 = In Ricarica (Erogazione attiva)
STATE_COMPLETE   = 3;       % 3 = Ricarica Completata (Auto ancora ferma nello stallo)
STATE_FAULT      = 4;       % 4 = Guasto / Manutenzione (Fuori servizio)

%% 6. PARAMETRI ECONOMICI E AMBIENTALI (per calcolo KPI finali)
Costo_energia_rete = 0.25;  % Costo medio energia prelevata da rete [Euro/kWh]
Fattore_CO2_rete   = 0.256; % Emissioni medie rete elettrica nazionale [kg CO2 / kWh]

fprintf('=========================================================\n');
fprintf('  SCENARIO 5 - GIORNATA NUVOLOSA (CON BESS) PRONTO!\n');
fprintf('  - Colonnine: %d (Potenza: %.1f kW, Limite Rete: %.1f kW)\n', N_colonnine, P_chg_nominale, P_grid_max);
fprintf('  - Potenza di Picco Fotovoltaico: %.1f kWp (IRRAGGIAMENTO RIDOTTO)\n', P_pv_peak);
fprintf('  - Batteria BESS: %.1f kWh (SoC iniziale: %.0f%%, SoC min: %.0f%%)\n', E_batt_max, SoC_iniziale, SoC_min);
fprintf('  - Comportamento: Batteria interviene fino al 20%% di riserva, poi subentro Rete\n');
fprintf('=========================================================\n');
