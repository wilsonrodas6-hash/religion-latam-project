# Religious Identity in Latin America, 2009-2017

An analysis of how religious affiliation changed across 18 Latin American countries between 2009 and 2017, and which groups drove the change. Built in R with six waves of the Latinobarómetro survey.

This is a capstone project for the Google Data Analytics Certificate. The client, **Meridian Insights Group**, and the stakeholder, **Dr. Elena Vargas**, are fictional. I created them so the project would work like real client work: a brief, a deliverable for a named audience, and a decision log.

## The question

How has religious affiliation changed across Latin America between 2009 and 2017, and which groups (by country, age and education level) are driving the change?

## What I found

- **Catholic identification fell and "no religion" rose.** Across the 18 countries, the Catholic share fell from 70.9% to 59.9%. "No religion" rose from 10.7% to 18.7%, and Evangelical/Protestant identification rose from 15.7% to 18.3%.
- **The decline was widespread but uneven.** The Catholic share fell clearly in 16 of 18 countries, from about 6 points in Ecuador and Peru to more than 26 in the Dominican Republic. Mexico and Paraguay showed no change beyond the margin of error.
- **Younger people moved the most.** Among 16-25 year-olds, the Catholic share fell from 66.5% to 50.7%. Among people aged 61 and over, it fell from 76.0% to 70.7%.
- **Ecuador stays among the most Catholic countries** (83.6% to 77.1%), and its shift went mostly to Evangelical/Protestant churches, not to "no religion".
- **Education does not explain the change.** The shift happened at every education level, and I found no consistent relationship.
- **One result needs caution.** The jump in "no religion" between 2015 and 2016 comes almost entirely from five countries (the Dominican Republic, Nicaragua, El Salvador, Mexico and Honduras). The data cannot show whether it is a real change or a measurement difference.

![Share of each religious group by year](04_analyze/outputs/trend_religion.png)

One-page summary: [one_page_summary.pdf](05_share/one_page_summary.pdf). Full report: [capstone_report.pdf](05_share/capstone_report.pdf).

## Data

- **Source:** Corporación Latinobarómetro, https://www.latinobarometro.org. Waves 2009, 2011, 2013, 2015, 2016 and 2017 (English-language SAV files).
- **Terms:** The data sets are available for non-commercial research, teaching and publication. I have not included the raw files in this repository. To rerun the analysis, download them from the source and place them in `raw_data/` as described below.
- **Citation:** Corporación Latinobarómetro. (2009, 2011, 2013, 2015, 2016, 2017) [Data sets]. https://www.latinobarometro.org. Accessed November 2026.

## How the project is organized

```
religion-latam-project/
  README.md
    decision_log.md                every analysis choice, with the reason and alternatives
  scripts/
    01_build_harmonized_data.R   reads the raw SAV files and builds one harmonized dataset
    02_analysis.R                the analysis: trends, countries, age, education, the 2015-16 jump
  raw_data/                      not included; download from the source (see Data)
  processed_data/                harmonized dataset, processing notes, variable map, QA summaries
  04_analyze/outputs/            charts and result tables
  
```

## How to rerun it

1. Download the six English-language SAV files from Latinobarómetro and place them in `raw_data/`. `scripts/01_build_harmonized_data.R` lists the exact paths it expects.
2. Open the project in RStudio and install the packages: `haven`, `dplyr`, `tidyr` and `ggplot2`.
3. Run `scripts/01_build_harmonized_data.R`. It checks the row count of each wave and saves the harmonized dataset.
4. Run `scripts/02_analysis.R`. It removes Spain (it appears in only two waves, so it is outside the 18-country scope) and writes the charts and tables to `04_analyze/outputs/`.

## Method notes

- **Harmonization.** Source variable names change between waves, so I built a variable map (`processed_data/variable_map_corrected.csv`) and used it to rename and recode religion, country, age, education and the survey weight into one dataset of 126,211 rows (121,266 after removing Spain).
- **Religion groups.** Catholic, Evangelical/Protestant, No religion, Other religion. "Don't know" and "no answer" are excluded from percentages.
- **Age.** I used the age bands available in all six waves: 16-25, 26-40, 41-60 and 61+. Exact age was not used in any result.
- **Weights.** Percentages use each wave's survey weight. Regional figures are averages across the 18 countries, so each country counts equally regardless of size.
- **Margins of error.** Changes smaller than the margin of error are reported as "within noise".
- Every analysis choice is recorded in the decision log.

## Limitations

- The 2015 to 2016 rise in "no religion" cannot be explained with this data (see above).
- The data shows patterns, not causes, and ends in 2017, so there is no forecasting.
- The religion categories were grouped for comparison, and other researchers might group them differently.
- The devoutness question was not analyzed because its wording differs between waves and it is missing in 2016.

## Tools

R (haven, dplyr, tidyr, ggplot2), RStudio.

## Contact

Wilson Rodas
[LinkedIn](https://www.linkedin.com/in/wil-rodas-44a12bb7/) | wildia66@icloud.com