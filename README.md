# ⚡ Smart EV Parking Lot — Microgrid Fotovoltaica con Accumulo BESS

> **Modellazione, controllo a eventi discreti (Simulink/Stateflow) e Digital Twin 3D di un parcheggio intelligente per veicoli elettrici con pensilina fotovoltaica da 10 kWp, batteria LFP da 50 kWh e arbitraggio FIFO entro il vincolo di rete da 22 kW.**  
> Progetto accademico — Corso di *Smart City and Smart Grid* (Università degli Studi di Salerno, DISA-MIS) · A.A. 2025/2026.

---

## 📌 Panoramica del Progetto

Il progetto progetta e valida in ambiente **MATLAB / Simulink / Stateflow** (simulazione discreta su 24 ore con passo $T_s = 1\,\text{s}$) una microgrid per la ricarica coordinata di **4 veicoli elettrici** in contesto aziendale/universitario.

L'architettura concilia tre obiettivi ingegneristici:
- **Salvaguardia della rete pubblica:** limite rigido di potenza contrattuale a **22 kW** tramite coda **FIFO** (*First-In, First-Out*) con massimo **2 colonnine attive in contemporanea** ($2 \times 7{,}4 = 14{,}8\,\text{kW}$, margine di sicurezza del 32,7%).
- **Massimizzazione dell'autoconsumo rinnovabile:** accoppiamento tra pensilina fotovoltaica (**10 kWp**, $\sim 50\,\text{m}^2$, $89{,}13\,\text{kWh/g}$ sereno) e sistema di accumulo elettrochimico **BESS LFP da 50 kWh** ($400\,\text{V}$, $125\,\text{Ah}$, soglia salvavita $SoC_{\min} = 20\%$ pari a $10\,\text{kWh}$ di riserva).
- **Resilienza operativa ai guasti:** gestione di guasti hardware singoli o blackout totali con subentro istantaneo in 1 secondo della colonnina in coda e **conservazione in memoria** dei kWh già erogati (`energia_auto`).

---

## 🏗️ Architettura del Modello (Simulink & Stateflow)

```text
[Ingressi: 4x Pulse Generator (arrivi) + Clock + Guasti]
                          │
                          ▼
   ┌───────────────────────────────────────────────┐
   │  4 Colonnine Stateflow (Modo 3 · 7,4 kW cad.) │
   │  Super-stato Funzionamento:                   │
   │  0:Libera → 1:In_attesa → 2:In_ricarica       │
   │           → 3:Completata   |  4:Guasta        │
   └──────────────────────┬────────────────────────┘
                          │ richieste / tempi arrivo / P_load
                          ▼
   ┌────────────────┐  ┌──────────────┐  ┌──────────────────────────┐
   │  gestore (.m)  │  │   sole (.m)  │  │         rete (.m)        │
   │  Coda FIFO     │  │  Sinusoide   │  │  Priorità: PV → BESS     │
   │  max 2 slot    │  │  06:00–20:00 │  │  (blocco 20%) → Rete 22kW│
   └────────────────┘  └──────────────┘  └──────────────────────────┘
```

![Architettura Simulink](figures/fig_simulink_model.png)

---

## 🔬 Scenari Simulati e Risultati KPI (24 ore, con BESS 50 kWh)

Ogni veicolo richiede **15 kWh** di ricarica durante una sosta lavorativa di **9 ore** ($60\,\text{kWh}$ totali giornalieri).

| Scenario | Condizione Simulata | Carico [kWh] | Solare [kWh] | Rete [kWh] | SoC Min | Attesa Media | Costo Rete | CO₂ Evitata |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **S1 Nominale** | Arrivi scaglionati (08:00–09:30), 10 kWp | 60,01 | 89,13 | **0,00** | 48,92% | 30,8 min | **0,00 €** | **15,36 kg** |
| **S2 Guasto C1** | Guasto Colonna 1 (09:00–10:00), recupero 7,6 kWh | 60,02 | 89,13 | **0,00** | 48,92% | 30,8 min | **0,00 €** | **15,36 kg** |
| **S3 Blackout** | Guasto simultaneo tutte le colonnine (09:00–10:00) | 60,02 | 89,13 | **0,00** | 66,24% | 38,4 min | **0,00 €** | **15,36 kg** |
| **S4 Simultanei** | 4 arrivi contemporanei alle 08:00 (carico fisso 14,8 kW) | 60,01 | 89,13 | **0,00** | 41,52% | 60,8 min | **0,00 €** | **15,36 kg** |
| **S5 Nuvoloso** | Cielo coperto (3 kWp), blocco BESS al 20% ore 11:28 | 60,01 | 26,74 | **9,30** | **20,00%** | 30,8 min | **2,33 €** | **12,98 kg** |

### Impatto dell'Accumulo: Senza BESS vs Con BESS (50 kWh)

| Indicatore | S1 Senza BESS | S1 Con BESS | S5 Senza BESS | S5 Con BESS |
| :--- | :---: | :---: | :---: | :---: |
| **Prelievo da Rete [kWh]** | 25,54 | **0,00 (-100%)** | 49,30 | **9,30 (-81,1%)** |
| **Autosufficienza Energetica** | 57,4% | **100,0%** | 17,9% | **84,5%** |
| **Spesa Giornaliera (0,25 €/kWh)** | 6,39 € | **0,00 € (-100%)** | 12,33 € | **2,33 € (-81,1%)** |
| **CO₂ Evitata (0,256 kg/kWh ISPRA)** | 8,83 kg | **15,36 kg (+74%)** | 2,74 kg | **12,98 kg (+373%)** |

![Confronto KPI Con vs Senza BESS](figures/fig_kpi_confronto.png)

---

## 🎮 Digital Twin 3D Interattivo

Il repository include un **simulatore 3D interattivo** (`index.html`, basato su Three.js offline) che esegue nel browser le stesse equazioni discrete a $T_s = 1\,\text{s}$ del modello Simulink, permettendo di esplorare dal vivo tutti e 5 gli scenari (movimento del sole e ombre dinamiche, arrivo/sosta/uscita dei 4 veicoli, flussi energetici PV/BESS/Rete, blocco al 20% e surplus pomeridiano).

- **Uso in locale:** apri direttamente `index.html` con un doppio clic nel browser (100% offline).
- **Demo web (GitHub Pages):** attivando *Settings → Pages → Branch `main` / `(root)`*, il simulatore è accessibile online all'indirizzo `https://salvatoredeg-create.github.io/smart-ev-parking-lot-bess/`.

---

## 📂 Struttura della Repository

| Percorso | Tipologia | Descrizione |
| :--- | :--- | :--- |
| `docs/Relazione_Salvatore_De_Gregorio.pdf` | Relazione Tecnica | Documento tecnico completo (modellazione fisica, norme CEI 0-21 / CEI EN 62619, scenari, KPI e sviluppi futuri). |
| `docs/Presentazione_Smart_EV_Parking_Salvatore_De_Gregorio.pptx` | Presentazione | Slide utilizzate per la discussione orale del progetto. |
| `simulink/Scenario_1_Nominale_Soleggiato/` | Simulink / MATLAB | `progetto.slx` + `parametri_iniziali.m` — Caso nominale soleggiato (10 kWp). |
| `simulink/Scenario_2_Guasto_Singola_Colonnina/` | Simulink / MATLAB | `progetto.slx` + `parametri_iniziali.m` — Guasto Colonna 1 (09:00–10:00) con recupero memoria. |
| `simulink/Scenario_3_Guasto_Totale_Colonnine/` | Simulink / MATLAB | `progetto.slx` + `parametri_iniziali.m` — Blackout simultaneo di tutte le colonnine (09:00–10:00). |
| `simulink/Scenario_4_Arrivi_Simultanei_Ore_8/` | Simulink / MATLAB | `progetto.slx` + `parametri_iniziali.m` — Stress test 4 arrivi contemporanei alle 08:00. |
| `simulink/Scenario_5_Giornata_Nuvolosa/` | Simulink / MATLAB | `progetto.slx` + `parametri_iniziali.m` — Irraggiamento ridotto (3 kWp) e cut-off BESS al 20%. |
| `scripts/genera_figure_bess.m` | Script MATLAB | Generazione automatica dei grafici di stato, potenze, SoC e confronto KPI Con/Senza BESS. |
| `index.html` + `js/three.min.js` | Digital Twin 3D | Simulatore interattivo WebGL offline dei 5 scenari + visualizzatore grafici MATLAB. |
| `figures/` | Grafici (300 DPI) | Output ufficiali delle simulazioni MATLAB R2026b, schema Simulink e macchina a stati Stateflow. |

---

## ⚙️ Tecnologie e Avvio Rapido

- **Modellazione & Simulazione:** MATLAB, Simulink, Stateflow (testato su **MATLAB R2026b**).
- **Digital Twin 3D:** HTML5, CSS3, JavaScript (ES6), Three.js (UMD locale offline).
- **Documentazione:** LaTeX (relazione PDF) e Microsoft PowerPoint.

### Esecuzione di uno scenario in MATLAB/Simulink
1. Apri MATLAB e imposta come cartella corrente uno dei 5 scenari in `simulink/Scenario_X_.../`.
2. Esegui lo script di inizializzazione nella Command Window:
   ```matlab
   run('parametri_iniziali.m')
   ```
3. Apri `progetto.slx` e avvia la simulazione (**Run**, durata `86400 s`).

---

## 🎓 Crediti Accademici

- **Autore:** Salvatore De Gregorio — Corso di Laurea Magistrale in *Data Science e Artificial Intelligence* (DISA-MIS, Università degli Studi di Salerno).
- **Insegnamento:** *Smart City and Smart Grid* — Docenti: **Prof. Pierluigi Siano**, **Prof. Mariano Acone**.
