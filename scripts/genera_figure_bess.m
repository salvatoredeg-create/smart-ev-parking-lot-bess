%% ========================================================================
%  SCRIPT AUTOMATIZZATO: GENERAZIONE FIGURE HD PER PROGETTO PARCHEGGIO SMART
%  CON SISTEMA DI ACCUMULO ELETTROCHIMICO BESS (50 kWh, 125 Ah @ 400 V)
%  - Grafici degli STATI separati per singola colonnina (4 tile + 1 tile energie)
%  - Grafici delle POTENZE e dinamica SoC con marker dinamici esatti
%  ========================================================================
clc; clear; close all;
fprintf('>>> Avvio generazione figure ad alta risoluzione con BESS (V2)...\n');

base_dir = 'C:\Users\Salvatore\OneDrive - Università di Salerno\Desktop\smart city\progetto\Simulazioni_Scenari_In_Simulink_Con_Batteria';
fig_dir = fullfile(base_dir, 'figures');
if ~exist(fig_dir, 'dir')
    mkdir(fig_dir);
end

scenarios = {
    'Scenario_1_Nominale_Soleggiato', ...
    'Scenario_2_Guasto_Singola_Colonnina', ...
    'Scenario_3_Guasto_Totale_Colonnine', ...
    'Scenario_4_Arrivi_Simultanei_Ore_8', ...
    'Scenario_5_Giornata_Nuvolosa'
};

sim_data = struct();

% Palette Colori Professionale (Stile Pubblicazione IEEE / Dark Accent)
c_load  = [0.85, 0.20, 0.20]; % Rosso corallo intenso
c_pv    = [0.95, 0.70, 0.10]; % Giallo oro caldo
c_batt  = [0.10, 0.75, 0.45]; % Verde smeraldo BESS
c_rete  = [0.15, 0.45, 0.85]; % Blu istituzionale rete
c_sprec = [0.55, 0.55, 0.55]; % Grigio medio eccedenza
c_soc   = [0.00, 0.65, 0.85]; % Ciano brillante SoC
cols = [
    0.00, 0.45, 0.74;  % Colonna 1 - Blu
    0.85, 0.33, 0.10;  % Colonna 2 - Arancio
    0.47, 0.67, 0.19;  % Colonna 3 - Verde
    0.49, 0.18, 0.56   % Colonna 4 - Viola
];

%% SIMULAZIONE DI TUTTI GLI SCENARI ED ESTRAZIONE SEGNALI
for s = 1:length(scenarios)
    scen_name = scenarios{s};
    scen_path = fullfile(base_dir, scen_name);
    cd(scen_path);
    fprintf('  Simulazione: %s ...\n', scen_name);
    
    run('parametri_iniziali.m');
    load_system('progetto');
    simOut = sim('progetto', 'StopTime', '86400');
    
    t = simOut.tout;
    t_h = t / 3600;
    dt = mean(diff(t));
    
    P_load  = simOut.logsout.get('P_load').Values.Data;
    P_pv    = simOut.logsout.get('P_pv').Values.Data;
    P_rete  = simOut.logsout.get('P_rete').Values.Data;
    P_batt  = simOut.logsout.get('P_batt').Values.Data;
    SoC     = simOut.logsout.get('SoC').Values.Data;
    P_sprec = simOut.logsout.get('P_sprecata').Values.Data;
    
    stato1  = simOut.logsout.get('stato1').Values.Data;
    stato2  = simOut.logsout.get('stato2').Values.Data;
    stato3  = simOut.logsout.get('stato3').Values.Data;
    stato4  = simOut.logsout.get('stato4').Values.Data;
    
    E1      = simOut.logsout.get('E1').Values.Data;
    E2      = simOut.logsout.get('E2').Values.Data;
    E3      = simOut.logsout.get('E3').Values.Data;
    E4      = simOut.logsout.get('E4').Values.Data;
    
    d.t_h = t_h;
    d.P_load = P_load;
    d.P_pv = P_pv;
    d.P_rete = P_rete;
    d.P_batt = P_batt;
    d.SoC = SoC;
    d.P_sprec = P_sprec;
    d.stati = [stato1, stato2, stato3, stato4];
    d.energie = [E1, E2, E3, E4];
    d.E_load = sum(P_load) * dt / 3600;
    d.E_pv = sum(P_pv) * dt / 3600;
    d.E_rete = sum(P_rete) * dt / 3600;
    d.E_sprec = sum(P_sprec) * dt / 3600;
    
    [d.min_soc, d.min_idx] = min(SoC);
    d.t_min_soc = t_h(d.min_idx);
    
    idx_100 = find(t_h > d.t_min_soc & SoC >= 99.999, 1, 'first');
    if ~isempty(idx_100)
        d.t_100_soc = t_h(idx_100);
        d.has_100 = true;
    else
        d.has_100 = false;
        d.t_100_soc = NaN;
    end
    d.fin_soc = SoC(end);
    
    sim_data.(scen_name) = d;
    close_system('progetto', 0);
end

cd(base_dir);
fprintf('>>> Tutte le simulazioni completate con successo!\n');

%% ========================================================================
%  FUNZIONE LOCALE: GENERATORE GRAFICO STATI A 5 TILE PER OGNI SCENARIO
%  ========================================================================
scen_titles = {
    'Scenario 1 (Nominale Soleggiato): Evoluzione Stati Stateflow ed Energia';
    'Scenario 2 (Guasto Colonna 1 ore 09:00-10:00): Riassegnazione Slot ed Energia';
    'Scenario 3 (Guasto Totale ore 09:00-10:00): Blackout e Ripartenza Ordinata';
    'Scenario 4 (Arrivi Simultanei ore 08:00): Accodamento FIFO ed Energia';
    'Scenario 5 (Giornata Nuvolosa): Evoluzione Stati ed Energia con Picco Solare 3 kW'
};

for s = 1:length(scenarios)
    scen_name = scenarios{s};
    d = sim_data.(scen_name);
    
    f_stati = figure('Color', 'w', 'Position', [100, 50, 1100, 780], 'Visible', 'off');
    tiledlayout(5, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
    
    % Tile 1..4: Stati delle singole colonnine
    for c = 1:4
        nexttile;
        hold on; grid on; box on;
        
        % Evidenziazione guasto con fascia colorata
        if s == 2 && c == 1
            patch([9 10 10 9], [-0.4 -0.4 4.5 4.5], [1 0.85 0.85], 'EdgeColor', 'none', 'DisplayName', 'Guasto (09:00-10:00)');
        elseif s == 3
            patch([9 10 10 9], [-0.4 -0.4 4.5 4.5], [1 0.85 0.85], 'EdgeColor', 'none', 'DisplayName', 'Blackout (09:00-10:00)');
        end
        
        stairs(d.t_h, d.stati(:, c), 'LineWidth', 2.0, 'Color', cols(c, :), 'DisplayName', sprintf('Stato Colonna %d', c));
        xlim([6, 18]); ylim([-0.4, 4.5]);
        yticks([0 1 2 3 4]);
        yticklabels({'0:Libera', '1:Ricarica', '2:Compl.', '3:Guasto', '4:Attesa'});
        ylabel(sprintf('Colonna %d', c), 'FontWeight', 'bold', 'FontSize', 10);
        
        if c == 1
            title(scen_titles{s}, 'FontSize', 12, 'FontWeight', 'bold');
        end
    end
    
    % Tile 5: Curve di Energia di tutte e 4 le colonnine
    nexttile;
    hold on; grid on; box on;
    if s == 2
        patch([9 10 10 9], [0 0 17 17], [1 0.85 0.85], 'EdgeColor', 'none', 'DisplayName', 'Guasto Colonna 1');
    elseif s == 3
        patch([9 10 10 9], [0 0 17 17], [1 0.85 0.85], 'EdgeColor', 'none', 'DisplayName', 'Blackout Generale');
    end
    for c = 1:4
        plot(d.t_h, d.energie(:, c), 'LineWidth', 2.0, 'Color', cols(c, :), ...
            'DisplayName', sprintf('Auto %d (%.1f kWh)', c, d.energie(end, c)));
    end
    yline(15.0, '--k', 'Target: 15 kWh', 'LineWidth', 1.5, 'LabelHorizontalAlignment', 'left', 'FontSize', 9);
    xlim([6, 18]); ylim([0, 17]);
    xlabel('Ora del Giorno [h]', 'FontWeight', 'bold', 'FontSize', 10);
    ylabel('Energia [kWh]', 'FontWeight', 'bold', 'FontSize', 10);
    legend('Location', 'southeast', 'NumColumns', 4, 'FontSize', 8.5);
    
    fig_filename = sprintf('fig_scen%d_stati.png', s);
    fprintf('Salvataggio %s ...\n', fig_filename);
    exportgraphics(f_stati, fullfile(fig_dir, fig_filename), 'Resolution', 300);
    
    % Manteniamo anche i nomi storici per compatibilità LaTeX
    if s == 2
        copyfile(fullfile(fig_dir, fig_filename), fullfile(fig_dir, 'fig_scen2_guasto_singolo.png'));
    elseif s == 3
        copyfile(fullfile(fig_dir, fig_filename), fullfile(fig_dir, 'fig_scen3_guasto_totale.png'));
    elseif s == 4
        copyfile(fullfile(fig_dir, fig_filename), fullfile(fig_dir, 'fig_scen4_simultaneo.png'));
    end
    close(f_stati);
end

%% ========================================================================
%  GRAFICI DELLE POTENZE E DINAMICA BESS CON MARKER ESATTI
%  ========================================================================

% SCENARIO 1: Potenze & SoC
fprintf('Generazione fig_scen1_potenze.png con marker esatti...\n');
d1 = sim_data.Scenario_1_Nominale_Soleggiato;
f_p1 = figure('Color', 'w', 'Position', [100, 100, 1100, 720], 'Visible', 'off');

subplot(2, 1, 1);
hold on; grid on; box on;
plot(d1.t_h, d1.P_load, 'Color', c_load, 'LineWidth', 2.2, 'DisplayName', 'Carico EV Totale (P_{load})');
plot(d1.t_h, d1.P_pv, 'Color', c_pv, 'LineWidth', 2.2, 'DisplayName', 'Produzione Solare (P_{pv}, 10 kWp)');
plot(d1.t_h, d1.P_batt, 'Color', c_batt, 'LineWidth', 2.0, 'DisplayName', 'Batteria BESS (P_{batt}, +Carica / -Scarica)');
plot(d1.t_h, d1.P_rete, 'Color', c_rete, 'LineWidth', 2.0, 'DisplayName', 'Prelievo da Rete (P_{rete} = 0 kW)');
plot(d1.t_h, d1.P_sprec, ':', 'Color', c_sprec, 'LineWidth', 1.8, 'DisplayName', 'Surplus Residuo (P_{sprec})');
yline(22.0, '--r', 'Limite Contrattuale (22 kW)', 'DisplayName', 'Limite Contrattuale (22 kW)', 'LineWidth', 1.5, 'FontSize', 9);
xlim([6, 20]); ylim([-16, 23]);
xlabel('Ora del Giorno [h]', 'FontSize', 11, 'FontWeight', 'bold');
ylabel('Potenza Istantanea [kW]', 'FontSize', 11, 'FontWeight', 'bold');
title('Scenario 1: Bilancio Energetico Microgrid con BESS (Autosufficienza 100%)', 'FontSize', 12, 'FontWeight', 'bold');
legend('Location', 'northeast', 'FontSize', 9.5);

subplot(2, 1, 2);
hold on; grid on; box on;
plot(d1.t_h, d1.SoC, 'Color', c_soc, 'LineWidth', 2.5, 'DisplayName', 'Stato di Carica SoC [%]');
yline(20.0, '--r', 'Riserva Minima (20% SoC)', 'DisplayName', 'Soglia di Sicurezza (20% SoC)', 'LineWidth', 1.8, 'FontSize', 9.5);
yline(100.0, ':k', 'Capacita Massima (100%)', 'DisplayName', 'Capacita Massima (100%)', 'LineWidth', 1.2, 'FontSize', 9);

% Marker esatti calcolati dai dati simulati:
h_min = floor(d1.t_min_soc); m_min = round(mod(d1.t_min_soc*60, 60));
plot(d1.t_min_soc, d1.min_soc, 'ro', 'MarkerSize', 8, 'MarkerFaceColor', 'r', ...
    'DisplayName', sprintf('Minimo SoC: %.1f%% (Ore %02d:%02d)', d1.min_soc, h_min, m_min));

h_100 = floor(d1.t_100_soc); m_100 = round(mod(d1.t_100_soc*60, 60));
plot(d1.t_100_soc, 100.0, 'go', 'MarkerSize', 8, 'MarkerFaceColor', 'g', ...
    'DisplayName', sprintf('Ricarica Completa al 100%% (Ore %02d:%02d)', h_100, m_100));

xlim([6, 20]); ylim([10, 105]);
xlabel('Ora del Giorno [h]', 'FontSize', 11, 'FontWeight', 'bold');
ylabel('Stato di Carica Batteria [%]', 'FontSize', 11, 'FontWeight', 'bold');
title('Dinamica dello Stato di Carica (SoC) del Pacco Batteria BESS da 50 kWh', 'FontSize', 12, 'FontWeight', 'bold');
legend('Location', 'southeast', 'FontSize', 9.5);

exportgraphics(f_p1, fullfile(fig_dir, 'fig_scen1_potenze.png'), 'Resolution', 300);
close(f_p1);

% SCENARIO 2: Potenze & SoC
fprintf('Generazione fig_scen2_potenze.png ...\n');
d2 = sim_data.Scenario_2_Guasto_Singola_Colonnina;
f_p2 = figure('Color', 'w', 'Position', [100, 100, 1100, 720], 'Visible', 'off');
subplot(2, 1, 1);
hold on; grid on; box on;
plot(d2.t_h, d2.P_load, 'Color', c_load, 'LineWidth', 2.2, 'DisplayName', 'Carico Totale (P_{load})');
plot(d2.t_h, d2.P_pv, 'Color', c_pv, 'LineWidth', 2.0, 'DisplayName', 'Solare (P_{pv})');
plot(d2.t_h, d2.P_batt, 'Color', c_batt, 'LineWidth', 2.0, 'DisplayName', 'Batteria BESS (P_{batt})');
plot(d2.t_h, d2.P_rete, 'Color', c_rete, 'LineWidth', 2.0, 'DisplayName', 'Rete (P_{rete} = 0 kW)');
xlim([6, 20]); ylim([-16, 23]);
xlabel('Ora del Giorno [h]', 'FontSize', 11, 'FontWeight', 'bold');
ylabel('Potenza Istantanea [kW]', 'FontSize', 11, 'FontWeight', 'bold');
yline(22.0, '--r', 'Limite Contrattuale (22 kW)', 'DisplayName', 'Limite Contrattuale (22 kW)', 'LineWidth', 1.5);
title('Scenario 2: Bilancio Energetico con Guasto Colonna 1 (Ore 09:00-10:00) e Zero Prelievo da Rete', 'FontSize', 12, 'FontWeight', 'bold');
legend('Location', 'northeast', 'FontSize', 9.5);

subplot(2, 1, 2);
hold on; grid on; box on;
plot(d2.t_h, d2.SoC, 'Color', c_soc, 'LineWidth', 2.5, 'DisplayName', 'Stato di Carica SoC [%]');
yline(20.0, '--r', 'Riserva Minima (20% SoC)', 'DisplayName', 'Soglia di Sicurezza (20% SoC)', 'LineWidth', 1.8);
yline(100.0, ':k', 'Capacita Massima (100%)', 'DisplayName', 'Capacita Massima (100%)', 'LineWidth', 1.2);
h_min2 = floor(d2.t_min_soc); m_min2 = round(mod(d2.t_min_soc*60, 60));
plot(d2.t_min_soc, d2.min_soc, 'ro', 'MarkerSize', 8, 'MarkerFaceColor', 'r', ...
    'DisplayName', sprintf('Minimo SoC: %.1f%% (Ore %02d:%02d)', d2.min_soc, h_min2, m_min2));
h_100_2 = floor(d2.t_100_soc); m_100_2 = round(mod(d2.t_100_soc*60, 60));
plot(d2.t_100_soc, 100.0, 'go', 'MarkerSize', 8, 'MarkerFaceColor', 'g', ...
    'DisplayName', sprintf('Ricarica 100%% (Ore %02d:%02d)', h_100_2, m_100_2));
xlim([6, 20]); ylim([10, 105]);
xlabel('Ora del Giorno [h]', 'FontSize', 11, 'FontWeight', 'bold');
ylabel('Stato di Carica [%]', 'FontSize', 11, 'FontWeight', 'bold');
title('Dinamica dello Stato di Carica (SoC) in Presenza di Guasto Singolo', 'FontSize', 12, 'FontWeight', 'bold');
legend('Location', 'southeast', 'FontSize', 9.5);
exportgraphics(f_p2, fullfile(fig_dir, 'fig_scen2_potenze.png'), 'Resolution', 300);
close(f_p2);

% SCENARIO 3: Potenze & SoC
fprintf('Generazione fig_scen3_potenze.png ...\n');
d3 = sim_data.Scenario_3_Guasto_Totale_Colonnine;
f_p3 = figure('Color', 'w', 'Position', [100, 100, 1100, 720], 'Visible', 'off');
subplot(2, 1, 1);
hold on; grid on; box on;
patch([9 10 10 9], [-16 -16 23 23], [1 0.85 0.85], 'EdgeColor', 'none', 'DisplayName', 'Blackout Generale (09:00-10:00)');
plot(d3.t_h, d3.P_load, 'Color', c_load, 'LineWidth', 2.2, 'DisplayName', 'Carico Totale (P_{load})');
plot(d3.t_h, d3.P_pv, 'Color', c_pv, 'LineWidth', 2.0, 'DisplayName', 'Solare (P_{pv})');
plot(d3.t_h, d3.P_batt, 'Color', c_batt, 'LineWidth', 2.0, 'DisplayName', 'Batteria BESS (P_{batt})');
plot(d3.t_h, d3.P_rete, 'Color', c_rete, 'LineWidth', 2.0, 'DisplayName', 'Rete (P_{rete} = 0 kW)');
xlim([6, 20]); ylim([-16, 23]);
xlabel('Ora del Giorno [h]', 'FontSize', 11, 'FontWeight', 'bold');
ylabel('Potenza Istantanea [kW]', 'FontSize', 11, 'FontWeight', 'bold');
yline(22.0, '--r', 'Limite Contrattuale (22 kW)', 'DisplayName', 'Limite Contrattuale (22 kW)', 'LineWidth', 1.5);
title('Scenario 3: Bilancio Energetico con Blackout Generale (Ore 09:00-10:00)', 'FontSize', 12, 'FontWeight', 'bold');
legend('Location', 'northeast', 'FontSize', 9.5);

subplot(2, 1, 2);
hold on; grid on; box on;
patch([9 10 10 9], [10 10 105 105], [1 0.85 0.85], 'EdgeColor', 'none', 'DisplayName', 'Blackout (SoC in Standby a 66.2%)');
plot(d3.t_h, d3.SoC, 'Color', c_soc, 'LineWidth', 2.5, 'DisplayName', 'Stato di Carica SoC [%]');
yline(20.0, '--r', 'Riserva Minima (20% SoC)', 'DisplayName', 'Soglia di Sicurezza (20% SoC)', 'LineWidth', 1.8);
yline(100.0, ':k', 'Capacita Massima (100%)', 'DisplayName', 'Capacita Massima (100%)', 'LineWidth', 1.2);
h_min3 = floor(d3.t_min_soc); m_min3 = round(mod(d3.t_min_soc*60, 60));
plot(d3.t_min_soc, d3.min_soc, 'ro', 'MarkerSize', 8, 'MarkerFaceColor', 'r', ...
    'DisplayName', sprintf('Minimo SoC: %.1f%% (Ore %02d:%02d)', d3.min_soc, h_min3, m_min3));
h_100_3 = floor(d3.t_100_soc); m_100_3 = round(mod(d3.t_100_soc*60, 60));
plot(d3.t_100_soc, 100.0, 'go', 'MarkerSize', 8, 'MarkerFaceColor', 'g', ...
    'DisplayName', sprintf('Ricarica 100%% (Ore %02d:%02d)', h_100_3, m_100_3));
xlim([6, 20]); ylim([10, 105]);
xlabel('Ora del Giorno [h]', 'FontSize', 11, 'FontWeight', 'bold');
ylabel('Stato di Carica [%]', 'FontSize', 11, 'FontWeight', 'bold');
title('Dinamica dello Stato di Carica (SoC) durante il Blackout e Ripresa Energetica', 'FontSize', 12, 'FontWeight', 'bold');
legend('Location', 'southeast', 'FontSize', 9.5);
exportgraphics(f_p3, fullfile(fig_dir, 'fig_scen3_potenze.png'), 'Resolution', 300);
close(f_p3);

% SCENARIO 4: Potenze & SoC
fprintf('Generazione fig_scen4_potenze.png ...\n');
d4 = sim_data.Scenario_4_Arrivi_Simultanei_Ore_8;
f_p4 = figure('Color', 'w', 'Position', [100, 100, 1100, 720], 'Visible', 'off');
subplot(2, 1, 1);
hold on; grid on; box on;
plot(d4.t_h, d4.P_load, 'Color', c_load, 'LineWidth', 2.2, 'DisplayName', 'Carico Totale (P_{load}, fisso a 14.8 kW)');
plot(d4.t_h, d4.P_pv, 'Color', c_pv, 'LineWidth', 2.0, 'DisplayName', 'Solare (P_{pv})');
plot(d4.t_h, d4.P_batt, 'Color', c_batt, 'LineWidth', 2.0, 'DisplayName', 'Batteria BESS (P_{batt})');
plot(d4.t_h, d4.P_rete, 'Color', c_rete, 'LineWidth', 2.0, 'DisplayName', 'Rete (P_{rete} = 0 kW)');
yline(22.0, '--r', 'Limite Contrattuale (22 kW)', 'DisplayName', 'Limite Contrattuale (22 kW)', 'LineWidth', 1.5);
xlim([6, 20]); ylim([-16, 23]);
xlabel('Ora del Giorno [h]', 'FontSize', 11, 'FontWeight', 'bold');
ylabel('Potenza Istantanea [kW]', 'FontSize', 11, 'FontWeight', 'bold');
title('Scenario 4: Bilancio Energetico con 4 Arrivi Contemporanei alle 08:00 (Zero Rete)', 'FontSize', 12, 'FontWeight', 'bold');
legend('Location', 'northeast', 'FontSize', 9.5);

subplot(2, 1, 2);
hold on; grid on; box on;
plot(d4.t_h, d4.SoC, 'Color', c_soc, 'LineWidth', 2.5, 'DisplayName', 'Stato di Carica SoC [%]');
yline(20.0, '--r', 'Riserva Minima (20% SoC)', 'DisplayName', 'Soglia di Sicurezza (20% SoC)', 'LineWidth', 1.8);
yline(100.0, ':k', 'Capacita Massima (100%)', 'DisplayName', 'Capacita Massima (100%)', 'LineWidth', 1.2);
h_min4 = floor(d4.t_min_soc); m_min4 = round(mod(d4.t_min_soc*60, 60));
plot(d4.t_min_soc, d4.min_soc, 'ro', 'MarkerSize', 8, 'MarkerFaceColor', 'r', ...
    'DisplayName', sprintf('Minimo SoC: %.1f%% (Ore %02d:%02d)', d4.min_soc, h_min4, m_min4));
h_100_4 = floor(d4.t_100_soc); m_100_4 = round(mod(d4.t_100_soc*60, 60));
plot(d4.t_100_soc, 100.0, 'go', 'MarkerSize', 8, 'MarkerFaceColor', 'g', ...
    'DisplayName', sprintf('Ricarica 100%% (Ore %02d:%02d)', h_100_4, m_100_4));
xlim([6, 20]); ylim([10, 105]);
xlabel('Ora del Giorno [h]', 'FontSize', 11, 'FontWeight', 'bold');
ylabel('Stato di Carica [%]', 'FontSize', 11, 'FontWeight', 'bold');
title('Dinamica dello Stato di Carica (SoC) nel Caso di Massima Contemporaneita', 'FontSize', 12, 'FontWeight', 'bold');
legend('Location', 'southeast', 'FontSize', 9.5);
exportgraphics(f_p4, fullfile(fig_dir, 'fig_scen4_potenze.png'), 'Resolution', 300);
close(f_p4);

% SCENARIO 5: Potenze & SoC (GIORNATA NUVOLOSA)
fprintf('Generazione fig_scen5_potenze.png (fig_scen5_nuvoloso.png) con marker esatti...\n');
d5 = sim_data.Scenario_5_Giornata_Nuvolosa;
idx_20 = find(d5.SoC <= 20.001, 1, 'first');
t_20 = d5.t_h(idx_20);
h_20 = floor(t_20); m_20 = round(mod(t_20*60, 60));

f_p5 = figure('Color', 'w', 'Position', [100, 100, 1100, 720], 'Visible', 'off');

subplot(2, 1, 1);
hold on; grid on; box on;
plot(d5.t_h, d5.P_load, 'Color', c_load, 'LineWidth', 2.2, 'DisplayName', 'Carico EV Totale (P_{load})');
plot(d5.t_h, d5.P_pv, 'Color', c_pv, 'LineWidth', 2.0, 'DisplayName', 'Solare Coperto (P_{pv}, 3 kWp)');
plot(d5.t_h, d5.P_batt, 'Color', c_batt, 'LineWidth', 2.0, 'DisplayName', 'Batteria BESS (P_{batt})');
plot(d5.t_h, d5.P_rete, 'Color', c_rete, 'LineWidth', 2.2, 'DisplayName', 'Prelievo da Rete (P_{rete}) - Intervento a Tutela Batteria');
xline(t_20, '--m', sprintf('Esaurimento Riserva Batteria (Ore %02d:%02d) -> Subentro Rete', h_20, m_20), ...
    'LineWidth', 1.8, 'FontSize', 9.5, 'LabelVerticalAlignment', 'top');
xlim([6, 20]); ylim([-16, 20]);
xlabel('Ora del Giorno [h]', 'FontSize', 11, 'FontWeight', 'bold');
ylabel('Potenza Istantanea [kW]', 'FontSize', 11, 'FontWeight', 'bold');
yline(22.0, '--r', 'Limite Contrattuale (22 kW)', 'DisplayName', 'Limite Contrattuale (22 kW)', 'LineWidth', 1.5);
title('Scenario 5 (Nuvoloso): Dinamica di Protezione BESS con Intervento della Rete Pubblica', 'FontSize', 12, 'FontWeight', 'bold');
legend('Location', 'northeast', 'FontSize', 9.5);

subplot(2, 1, 2);
hold on; grid on; box on;
plot(d5.t_h, d5.SoC, 'Color', c_soc, 'LineWidth', 2.5, 'DisplayName', 'Stato di Carica SoC [%]');
yline(20.0, '--r', 'Riserva Minima (20% SoC)', 'DisplayName', 'Soglia di Sicurezza (20% SoC)', 'LineWidth', 2.0, 'FontSize', 10);
plot(NaN, NaN, ':k', 'DisplayName', 'Capacita Massima (100%)', 'LineWidth', 1.2);
yline(100.0, ':k', 'Capacita Massima (100%)', 'HandleVisibility', 'off', 'LineWidth', 1.2);
plot(t_20, 20.0, 'ro', 'MarkerSize', 9, 'MarkerFaceColor', 'r', ...
    'DisplayName', sprintf('Blocco Scarica al 20.00%% SoC (Ore %02d:%02d) a Protezione Celle', h_20, m_20));
xlim([6, 20]); ylim([10, 105]);
xlabel('Ora del Giorno [h]', 'FontSize', 11, 'FontWeight', 'bold');
ylabel('Stato di Carica Batteria [%]', 'FontSize', 11, 'FontWeight', 'bold');
title('Blocco Determinante della Scarica a 20% di Riserva per la Salvaguardia delle Celle', 'FontSize', 12, 'FontWeight', 'bold');
legend('Location', 'southeast', 'FontSize', 10);

exportgraphics(f_p5, fullfile(fig_dir, 'fig_scen5_potenze.png'), 'Resolution', 300);
copyfile(fullfile(fig_dir, 'fig_scen5_potenze.png'), fullfile(fig_dir, 'fig_scen5_nuvoloso.png'));
close(f_p5);

%% ========================================================================
%  FIGURA COMPARATIVA KPI: SENZA BATTERIA VS CON BATTERIA BESS
%  ========================================================================
fprintf('Generazione fig_kpi_confronto.png ...\n');
f_kpi = figure('Color', 'w', 'Position', [100, 100, 1150, 650], 'Visible', 'off');

grid_scen1 = [25.53, 0.00];
grid_scen5 = [49.29, 9.30];
cost_scen1 = [6.38, 0.00];
cost_scen5 = [12.32, 2.33];
self_scen1 = [57.5, 100.0];
self_scen5 = [17.9, 84.5];
co2_ev_sc1 = [8.83, 15.36];

subplot(2, 2, 1);
b1 = bar([1, 2], [grid_scen1; grid_scen5], 0.7);
b1(1).FaceColor = [0.85, 0.35, 0.35];
b1(2).FaceColor = [0.15, 0.75, 0.45];
grid on; box on;
set(gca, 'XTickLabel', {'Scenario 1 (Soleggiato)', 'Scenario 5 (Nuvoloso)'}, 'FontSize', 10);
ylabel('Energia da Rete [kWh]', 'FontSize', 10, 'FontWeight', 'bold');
title('Prelievo Giornaliero da Rete Pubblica', 'FontSize', 11, 'FontWeight', 'bold');
legend({'Senza Batteria (Base)', 'Con Batteria BESS 50 kWh'}, 'Location', 'northeast', 'FontSize', 9);

subplot(2, 2, 2);
b2 = bar([1, 2], [cost_scen1; cost_scen5], 0.7);
b2(1).FaceColor = [0.85, 0.35, 0.35];
b2(2).FaceColor = [0.15, 0.75, 0.45];
grid on; box on;
set(gca, 'XTickLabel', {'Scenario 1 (Soleggiato)', 'Scenario 5 (Nuvoloso)'}, 'FontSize', 10);
ylabel('Costo Energia Rete [Euro/giorno]', 'FontSize', 10, 'FontWeight', 'bold');
title('Costo Giornaliero Energia dalla Rete (0.25 Euro/kWh)', 'FontSize', 11, 'FontWeight', 'bold');

subplot(2, 2, 3);
b3 = bar([1, 2], [self_scen1; self_scen5], 0.7);
b3(1).FaceColor = [0.85, 0.35, 0.35];
b3(2).FaceColor = [0.15, 0.75, 0.45];
grid on; box on;
set(gca, 'XTickLabel', {'Scenario 1 (Soleggiato)', 'Scenario 5 (Nuvoloso)'}, 'FontSize', 10);
ylabel('Autosufficienza Energetica [%]', 'FontSize', 10, 'FontWeight', 'bold');
title('Quota Rinnovabile Locale sul Fabbisogno Totale', 'FontSize', 11, 'FontWeight', 'bold');
ylim([0, 115]);

subplot(2, 2, 4);
b4 = bar([1, 2], [co2_ev_sc1; [3.05, 12.98]], 0.7);
b4(1).FaceColor = [0.85, 0.35, 0.35];
b4(2).FaceColor = [0.15, 0.75, 0.45];
grid on; box on;
set(gca, 'XTickLabel', {'Scenario 1 (Soleggiato)', 'Scenario 5 (Nuvoloso)'}, 'FontSize', 10);
ylabel('CO_2 Evitata [kg CO_2 / giorno]', 'FontSize', 10, 'FontWeight', 'bold');
title('Beneficio Ambientale (Emissioni Evitate)', 'FontSize', 11, 'FontWeight', 'bold');

exportgraphics(f_kpi, fullfile(fig_dir, 'fig_kpi_confronto.png'), 'Resolution', 300);
close(f_kpi);

fprintf('=========================================================================\n');
fprintf('  TUTTE LE FIGURE HD CON BESS (V2) GENERATE CON SUCCESSO IN:\n');
fprintf('  %s\n', fig_dir);
fprintf('=========================================================================\n');
