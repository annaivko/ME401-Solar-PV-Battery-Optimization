
# Thermal Performance and Capital-Cost Optimization of an Off-Grid Solar PV and Battery System

**Anna Ivko | Mechanical Engineering**  
Boise State University  
ME 401 — Engineering Systems and Applications  
Fall 2026

**Project Status:** Completed — Fall 2026

**Model Verification:** 36/36 tests passed

**Project Type:** Computational engineering feasibility study


## Project Overview

This project evaluates the technical feasibility and estimated capital cost of an off-grid photovoltaic (PV) and battery energy storage system for a hypothetical ten-household community near Kayenta, Arizona.

A modular MATLAB model integrates hourly meteorological data, residential electricity demand, photovoltaic heat transfer, battery dispatch, reliability constraints, and system sizing optimization.

## Engineering Objectives

- Characterize the available solar resource using NSRDB meteorological data.
- Evaluate the influence of module temperature on photovoltaic electrical generation.
- Simulate hourly electricity demand and battery operation.
- Identify minimum-cost configurations satisfying specified reliability constraints.
- Evaluate operational robustness and capital cost sensitivity.
- Develop an evidence-based engineering recommendation.

## Data and Modeling Parameters

| Parameter | Value |
|---|---:|
| Location | Kayenta, Arizona |
| Latitude | 36.73° N |
| Longitude | 110.26° W |
| Site elevation | 1,745 m |
| Meteorological dataset | NSRDB TMY-2025 |
| Simulation time step | 1 hour |
| Annual observations | 8,760 |
| Number of households | 10 |
| Annual electricity demand | 65,700 kWh |
| PV array tilt | 35° |
| PV orientation | South |
| Battery SOC limits | 10–90% |
| Battery round-trip efficiency | 90.25% |
| Assumed PV capital cost | $2,000/kWp |
| Assumed battery capital cost | $500/kWh |

Residential electricity demand is modeled rather than measured. Equipment costs are screening-level assumptions.

## Computational Methodology

The computational workflow includes:

1. Meteorological data processing and validation.
2. Temperature-dependent residential demand modeling.
3. Solar geometry and plane-of-array irradiation calculations.
4. Faiman photovoltaic module temperature modeling.
5. Temperature-corrected electrical generation.
6. Hourly battery dispatch and energy conservation.
7. Cyclic state-of-charge initialization.
8. Discrete minimum-capital-cost optimization.
9. Operational and economic sensitivity analysis.
10. Analytical and numerical verification.

Three successive optimization sweeps evaluated 4,672 design combinations, representing 3,997 unique configurations.

## Optimization Results

| Reliability Target | PV (kWp) | Battery (kWh) | Estimated CAPEX | Energy Served |
|---|---:|---:|---:|---:|
| 95% | 55 | 200 | $210,000 | 95.475% |
| 99% | 94 | 280 | $328,000 | 99.012% |
| 99.9% | 145 | 340 | $460,000 | 99.9035% |
| 100% | 124 | 490 | $493,000 | 100.000% |

## Recommended Configuration

The 124 kWp photovoltaic array and 490 kWh battery configuration is recommended as the preferred reliability-oriented solar-only feasibility design.

| Performance Metric | Result |
|---|---:|
| Estimated capital cost | $493,000 |
| Annual PV generation | 244,276.87 kWh |
| Annual electricity supplied | 65,700.00 kWh |
| Annual unmet demand | 0.00 kWh |
| Hours with unmet demand | 0 |
| Annual curtailed generation | 174,496.18 kWh |
| Annual battery conversion losses | 4,080.69 kWh |
| Solar curtailment | 71.43% |
| Combined stress-case energy served | 99.20% |

The selected configuration requires 7.17% greater initial capital investment than the minimum-cost 99.9% design but provides greater storage autonomy, lower annual unmet energy under adverse operating conditions, and complete demand coverage during the modeled meteorological year.

## Repository Structure

| File | Function |
|---|---|
| `main.m` | Complete computational workflow |
| `loadWeatherData.m` | Meteorological data processing |
| `generateDemand.m` | Residential electricity demand model |
| `calculatePVPower.m` | Solar geometry and PV thermal-electrical performance |
| `simulatePVStorage.m` | Battery dispatch and energy balances |
| `optimizeSystem.m` | Constrained system sizing optimization |
| `sensitivityAnalysis.m` | Operational and economic sensitivity |
| `validateModel.m` | Analytical and numerical verification |
| `generateFigures.m` | Technical figure generation |
| `weatherdataesa.csv` | NSRDB meteorological input data |
| `results/` | Final computational results |
| `results_initial/` | Initial optimization sweep |
| `results_expanded/` | Expanded optimization sweep |
| `results_refined/` | Refined optimization sweep |
| `figures/` | Technical figures |

## Reproducing the Results

### Requirements

- MATLAB R2026
- Source files and meteorological CSV included in this repository

### Execution

1. Download or clone the repository.
2. Open MATLAB.
3. Set the repository directory as the current working folder.
4. Execute the following command:

```matlab
main
```

The master script processes the meteorological data, generates the demand profile, simulates PV and battery performance, executes all three optimization sweeps, performs sensitivity analyses, verifies the computational models, and exports the final results and figures.

Generated output files include CSV results, a MATLAB workspace, and nine technical figures in PNG, PDF, and FIG formats.

## Model Verification

All 36 analytical and numerical verification tests passed.

Verification includes:

- Meteorological data integrity.
- Electricity demand normalization.
- Photovoltaic thermal and electrical calculations.
- Battery charging and discharging.
- State-of-charge and power constraints.
- Annual energy conservation.
- Minimum-cost design selection.
- Sensitivity analysis consistency.

The recommended configuration exhibited an annual energy balance residual of approximately 1.38 × 10⁻¹⁰ kWh.

End-to-end execution was successfully completed in the author's MATLAB environment.

## Selected Technical Figures

### System Sizing Optimization

![PV and Battery Reliability Map](figures/Fig05_Reliability_Map.png)

### Capital Cost and Reliability

![Pareto Frontier](figures/Fig06_Pareto_Frontier.png)

### Annual Energy Distribution

![Annual Energy Distribution](figures/Fig07_Energy_Distribution.png)

### Operational Sensitivity

![Operational Sensitivity](figures/Fig08_Operational_Sensitivity.png)

## Limitations

The proposed system represents a preliminary engineering feasibility design. Model limitations include:

- A single representative meteorological year.
- Synthetic residential electricity demand.
- Simplified capital cost estimates.
- Simplified battery degradation and thermal behavior.
- Hourly temporal resolution.
- Discrete system sizing increments.
- No comprehensive lifecycle cost analysis.
- No experimental system validation.

Complete modeled demand coverage does not guarantee uninterrupted electricity supply under actual operating conditions.

## AI Documentation

AI use was logged through OpenScience, introduced at the beginning of the semester. ChatGPT assisted with model formulation, debugging, verification tests, and visualization.

The author independently reviewed the AI-generated work, executed and debugged the MATLAB code, checked analytical calculations and numerical outputs, and verified the complete computational workflow.

All 36 computational verification tests passed. Experimental validation was not performed.

## Data and Technical References

- National Solar Radiation Database (NSRDB).
- Faiman, D. (2008). Assessing the outdoor operating temperature of photovoltaic modules. *Progress in Photovoltaics: Research and Applications*, 16(4), 307–315.
- NREL Annual Technology Baseline.
- U.S. Energy Information Administration.
- U.S. Department of Energy photovoltaic system cost benchmarks.

Complete technical references are provided in the accompanying engineering report.

## Author

Anna Ivko  
Department of Mechanical and Biomedical Engineering  
Boise State University  
Fall 2026
