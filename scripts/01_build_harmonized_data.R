# Load the English Latinobarometro SAV files, harmonize the target variables,
# and save a combined analysis file plus QA summaries.
# Run from the RStudio project root (the folder containing this script).

suppressPackageStartupMessages({
  library(haven)
  library(dplyr)
  library(readr)
  library(tibble)
})

data_folder <- file.path("raw_data")
output_folder <- file.path("processed_data")
dir.create(output_folder, showWarnings = FALSE, recursive = TRUE)

# Explicit source file paths avoid accidentally reading duplicate downloads.
source_files <- c(
  `2009` = file.path(data_folder, "Latinobarometro_2009_Data_sav", "Latinobarometro_2009_datos_eng_v2014_06_27.sav"),
  `2011` = file.path(data_folder, "Latinobarometro_2011_Data_sav", "Latinobarometro_2011_eng.sav"),
  `2013` = file.path(data_folder, "Latinobarometro_2013_Data_sav", "Latinobarometro2013Eng.sav"),
  `2015` = file.path(data_folder, "Latinobarometro_2015_Data_Sav", "Latinobarometro_2015_Eng.sav"),
  `2016` = file.path(data_folder, "Latinobarometro_2016_Data_Sav", "Latinobarometro2016Eng_v20170205.sav"),
  `2017` = file.path(data_folder, "Latinobarometro_2017_Data_Sav", "Latinobarometro2017Eng_v20180117.sav")
)
missing_files <- source_files[!file.exists(source_files)]
if (length(missing_files)) {
  stop("Missing expected English SAV file(s):\n", paste(missing_files, collapse = "\n"))
}

# Variable names vary in case and punctuation. Resolve them case-insensitively.
get_var <- function(data, requested_name, required = TRUE) {
  i <- match(tolower(requested_name), tolower(names(data)))
  if (is.na(i)) {
    if (required) stop("Required variable not found: ", requested_name)
    return(NULL)
  }
  data[[i]]
}

as_code <- function(x) {
  if (is.null(x)) return(rep(NA_real_, 0L))
  suppressWarnings(as.numeric(x))
}

# Respondent-level education summaries use the comparable 1-7 recode supplied
# in every wave, instead of treating age-at-school-completion as education.
education_labels <- c(
  `-4` = "Not asked",
  `-3` = "Not applicable",
  `-2` = "No answer / no data",
  `-1` = "Don't know",
  `1` = "Illiterate",
  `2` = "Primary incomplete",
  `3` = "Primary complete",
  `4` = "Secondary / vocational incomplete",
  `5` = "Secondary / vocational complete",
  `6` = "Higher education incomplete",
  `7` = "Higher education complete"
)

age_group_labels <- c(
  `1` = "16–25",
  `2` = "26–40",
  `3` = "41–60",
  `4` = "61+"
)

religion_labels <- c(
  `1` = "Catholic",
  `2` = "Evangelical, unspecified",
  `3` = "Evangelical Baptist",
  `4` = "Evangelical Methodist",
  `5` = "Evangelical Pentecostal",
  `6` = "Adventist",
  `7` = "Jehovah's Witness",
  `8` = "Mormon",
  `9` = "Jewish",
  `10` = "Protestant",
  `11` = "Afro-American religion / Umbanda",
  `12` = "Believer, not belonging to a church",
  `13` = "Agnostic",
  `14` = "Atheist",
  `15` = "Christian, unspecified (2013 category)",
  `16` = "Muslim (2013 category)",
  `17` = "Buddhist (2013 category)",
  `18` = "Orthodox (2013 category)",
  `19` = "Believer, unspecified (2013 category)",
  `96` = "Other religion",
  `97` = "No religion",
  `-3` = "Not applicable",
  `-1` = "Don't know",
  `-2` = "No answer / refused",
  `-4` = "Not asked"
)

valid_date <- function(year, month, day) {
  date_text <- sprintf("%04d-%02d-%02d", year, month, day)
  date <- suppressWarnings(as.Date(date_text, format = "%Y-%m-%d"))
  if (is.na(date) || format(date, "%Y-%m-%d") != date_text) return(as.Date(NA))
  date
}

age_on <- function(dob, interview_date) {
  if (is.na(dob) || is.na(interview_date)) return(NA_integer_)
  age <- as.integer(format(interview_date, "%Y")) - as.integer(format(dob, "%Y"))
  if (format(interview_date, "%m%d") < format(dob, "%m%d")) age <- age - 1L
  if (age < 0 || age > 110) return(NA_integer_)
  age
}

parse_2016_age <- function(x, interview_date, age_group_code) {
  # S6 contains numeric DDMMYYYY without guaranteed zero padding. Enumerate
  # valid day/month splits; use REEDAD to disambiguate, and leave exact age
  # missing when multiple valid interpretations produce different ages.
  raw <- as_code(x)
  result <- rep(NA_integer_, length(raw))
  group_bounds <- list(c(16L, 25L), c(26L, 40L), c(41L, 60L), c(61L, 110L))
  for (i in seq_along(raw)) {
    if (is.na(raw[i]) || raw[i] < 0 || is.na(interview_date[i])) next
    digits <- format(raw[i], scientific = FALSE, trim = TRUE)
    size <- nchar(digits)
    if (size < 6L || size > 8L) next
    year <- as.integer(substr(digits, size - 3L, size))
    dates <- as.Date(character())
    for (day_width in 1:2) for (month_width in 1:2) {
      if (day_width + month_width + 4L != size) next
      day <- as.integer(substr(digits, 1L, day_width))
      month <- as.integer(substr(digits, day_width + 1L, day_width + month_width))
      candidate <- valid_date(year, month, day)
      if (!is.na(candidate)) dates <- c(dates, candidate)
    }
    if (!length(dates)) next
    ages <- unique(vapply(dates, age_on, integer(1), interview_date = interview_date[i]))
    g <- age_group_code[i]
    if (!is.na(g) && g %in% 1:4) {
      bounds <- group_bounds[[as.integer(g)]]
      ages <- ages[ages >= bounds[1] & ages <= bounds[2]]
    }
    if (length(ages) == 1L) result[i] <- ages
  }
  result
}

parse_2017_age <- function(x, interview_date) {
  # S7 is YYYYMMDD. All valid dates have a four-digit year; month/day can be
  # one or two digits in the numeric SAV field. Keep an age only if its date
  # interpretation is unique.
  raw <- as_code(x)
  result <- rep(NA_integer_, length(raw))
  for (i in seq_along(raw)) {
    if (is.na(raw[i]) || raw[i] < 0 || is.na(interview_date[i])) next
    digits <- format(raw[i], scientific = FALSE, trim = TRUE)
    size <- nchar(digits)
    if (size < 6L || size > 8L) next
    year <- as.integer(substr(digits, 1L, 4L))
    remainder <- substr(digits, 5L, size)
    dates <- as.Date(character())
    for (month_width in 1:2) {
      day_width <- nchar(remainder) - month_width
      if (!day_width %in% 1:2) next
      month <- as.integer(substr(remainder, 1L, month_width))
      day <- as.integer(substr(remainder, month_width + 1L, nchar(remainder)))
      candidate <- valid_date(year, month, day)
      if (!is.na(candidate)) dates <- c(dates, candidate)
    }
    ages <- unique(vapply(dates, age_on, integer(1), interview_date = interview_date[i]))
    if (length(ages) == 1L) result[i] <- ages
  }
  result
}

map <- tribble(
  ~target_name, ~`2009_name`, ~`2011_name`, ~`2013_name`, ~`2015_name`, ~`2016_name`, ~`2017_name`, ~notes,
  "country", "idenpa", "idenpa", "idenpa", "idenpa", "idenpa", "idenpa", "Country interview code",
  "religion", "s7", "s18", "s14", "s16", "s8", "s9", "2013 also has codes 15–19; preserved as distinct categories",
  "age_years", "s6", "s17", "s11", "s13", "s6 (DOB)", "s7 (DOB)", "2016/2017 exact ages derived from DOB and interview date where unambiguous; invalid/ambiguous DOB left missing",
  "education_level_raw", "s12", "s21", "s17", "s19", "s13", "s14", "Respondent education level/type; raw codes vary by wave",
  "education_level_harmonized", "reeduc1", "reeduc1", "reeduc_1", "reeduc_1", "reeduc_1", "reeduc.1", "Common 1–7 recode used for cross-wave comparisons",
  "age_group_harmonized", "reedad", "reedad", "reedad", "reedad", "reedad", "reedad", "Common 1–4 age-band recode",
  "weight", "wt", "wt", "wt", "wt", "wt", "wt", "Wave sample weighting variable"
)

harmonize_wave <- function(year, path) {
  year_i <- as.integer(year)
  d <- read_sav(path, user_na = TRUE)

  country <- get_var(d, "IDENPA")
  country_code <- as_code(country)
  country_label <- as.character(as_factor(country, levels = "labels"))
  religion_code <- as_code(get_var(d, switch(year,
    `2009` = "s7", `2011` = "s18", `2013` = "s14",
    `2015` = "s16", `2016` = "s8", `2017` = "s9")))
  religion_label <- unname(religion_labels[as.character(religion_code)])
  unknown_religion <- !is.na(religion_code) & is.na(religion_label)
  religion_label[unknown_religion] <- paste0("Unmapped source code: ", religion_code[unknown_religion])

  # Exact age is directly recorded through 2015. In 2016/2017 it is calculated
  # from full date of birth and interview date (not birth year alone).
  age_group_code <- as_code(get_var(d, "REEDAD"))
  if (year_i <= 2015L) {
    age_years <- as_code(get_var(d, switch(year,
      `2009` = "s6", `2011` = "s17", `2013` = "s11", `2015` = "s13")))
    age_years[age_years < 0 | age_years > 110] <- NA_real_
  } else {
    dob_var <- get_var(d, if (year_i == 2016L) "s6" else "s7")
    interview_day <- as_code(get_var(d, "DIAREAL"))
    interview_month <- as_code(get_var(d, "MESREAL"))
    interview_date <- as.Date(sprintf("%04d-%02d-%02d", year_i, interview_month, interview_day))
    interview_date[is.na(interview_day) | is.na(interview_month)] <- as.Date(NA)
    if (year_i == 2016L) {
      age_years <- parse_2016_age(dob_var, interview_date, age_group_code)
    } else {
      age_years <- parse_2017_age(dob_var, interview_date)
    }
  }

  education_var <- switch(year,
    `2009` = "REEDUC1", `2011` = "REEDUC1", `2013` = "REEDUC_1",
    `2015` = "REEDUC_1", `2016` = "REEDUC_1", `2017` = "REEDUC.1")
  education_code <- as_code(get_var(d, education_var))
  education_label <- unname(education_labels[as.character(education_code)])
  age_group_label <- unname(age_group_labels[as.character(age_group_code)])

  tibble(
    year = year_i,
    country_code = country_code,
    country = country_label,
    religion_code = religion_code,
    religion = religion_label,
    age_years = age_years,
    age_group_code = age_group_code,
    age_group = age_group_label,
    education_code = education_code,
    education_level = education_label,
    weight = as_code(get_var(d, "WT")),
  )
}

harmonized <- bind_rows(lapply(names(source_files), function(y) harmonize_wave(y, source_files[[y]])))

# QA outputs: row counts, missingness, and source religion codes by year.
qa_summary <- harmonized %>%
  group_by(year) %>%
  summarise(
    n = n(),
    country_missing = sum(is.na(country_code)),
    religion_missing = sum(is.na(religion_code)),
    age_missing = sum(is.na(age_years)),
    age_group_missing = sum(is.na(age_group_code)),
    education_missing = sum(is.na(education_code)),
    weight_missing = sum(is.na(weight)),
    unmapped_religion = sum(grepl("^Unmapped source code:", religion, useBytes = TRUE), na.rm = TRUE),
    unmapped_education = sum(!is.na(education_code) & is.na(education_level)),
    unmapped_age_group = sum(!is.na(age_group_code) & is.na(age_group)),
    .groups = "drop"
  )

religion_qa <- harmonized %>%
  count(year, religion_code, religion, name = "n") %>%
  arrange(year, religion_code)

write_csv(map, file.path(output_folder, "variable_map_corrected.csv"), na = "")
write_csv(qa_summary, file.path(output_folder, "processing_qa_summary.csv"), na = "")
write_csv(religion_qa, file.path(output_folder, "religion_category_counts.csv"), na = "")
saveRDS(harmonized, file.path(output_folder, "latinobarometro_harmonized.rds"))
write_csv(harmonized, file.path(output_folder, "latinobarometro_harmonized.csv"), na = "")

cat("Processing complete. Rows by year:\n")
print(harmonized %>% count(year, name = "n"))
cat("\nQA summary:\n")
print(qa_summary, width = Inf)
cat("\nReligion codes not in the crosswalk:\n")
print(religion_qa %>% filter(grepl("^Unmapped source code:", religion)))
