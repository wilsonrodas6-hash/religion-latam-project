# Latinobarómetro processing phase

## Completed

Combined the English respondent-level SAV files for 2009, 2011, 2013, 2015, 2016, and 2017 into a common analysis dataset. Standardized country, religion, age, education, and weight fields; retained source codes; and wrote category-count and missingness summaries.

## Harmonization decisions

- **Country:** preserve `IDENPA` numeric code and labelled country name.
- **Religion:** preserve source codes and apply readable labels. The 2013 wave includes additional Christian, Muslim, Buddhist, Orthodox, and unspecified-believer responses (codes 15–19); these remain distinct rather than being collapsed into “Other.” Special values -1, -2, -3, and -4 retain their meanings when present.
- **Age:** use exact age from the respondent-age item through 2015. For 2016 and 2017, calculate age from date of birth and interview date only where the date can be interpreted safely. Use the provided `REEDAD` 1–4 recode as the comparable age-band variable across every wave.
- **Education:** the raw respondent education-level variables are 2009 S12, 2011 S21, 2013 S17, 2015 S19, 2016 S13, and 2017 S14. Use the supplied 1–7 `REEDUC` summary recode for cross-wave comparisons. This avoids confusing education level with age at completion of education.
- **Weight:** retain each wave’s `WT` value. Apply the survey weight in analyses and account for the wave/country sampling design as appropriate.

## Variable map corrections

The visible map had incorrect 2011 entries for age (`s6`, should be `s17`) and education (`s11`, should be `s21` for respondent education level/type). For consistency, the raw education-level fields for 2013 and 2015 should be `s17` and `s19`, not `s16` and `s18` (those are age-at-completion items). A corrected map is in `variable_map_corrected.csv`.

## QA findings and limitation

- Combined rows: 2009 22,690; 2011 20,204; 2013 22,663; 2015 20,250; 2016 20,204; 2017 20,200.
- All rows have a country code, religion code, harmonized age band, education summary code, and weight; no unmapped religion, education, or age-band codes were found.
- Exact age is unresolved for 625 of 20,204 cases in 2016 and 582 of 20,200 cases in 2017 because some DOB values are invalid or ambiguous in the source files. These remain missing in `age_years`; do not infer them from birth year alone. The age-band recode is complete for these records.

## Outputs

- `latinobarometro_harmonized.rds` and `.csv`: combined analysis dataset.
- `processing_qa_summary.csv`: row counts and missing/unmapped counts by wave.
- `religion_category_counts.csv`: religion categories and frequencies by wave.
- `variable_map_corrected.csv`: corrected source-variable map and harmonized fields.
