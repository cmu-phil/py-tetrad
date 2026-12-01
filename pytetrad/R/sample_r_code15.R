##
## This is an example of a script to use rJava to search data that are not
## all continuous, using the TetradSearch class in TetradSearch.R. The first
## part searches data with discrete and continuous columns; the second part
## searches data in which every column is discrete.
##
## Which score or test to use depends on the data:
##
##   every column continuous:  use_sem_bic; use_fisher_z
##   every column discrete:    use_bdeu; use_chi_square or use_g_square
##   both kinds of column:     use_conditional_gaussian_score or
##                             use_degenerate_gaussian_score;
##                             use_conditional_gaussian_test or
##                             use_degenerate_gaussian_test
##
## A column of the data frame is discrete if it is a factor, a character
## column or a logical column, and continuous if it is numeric. Note that
## read.table gives a column of whole numbers the type 'integer', which this
## class takes as continuous, so a column of codes has to be made a factor.
##
## The setup is that of sample_r_code12.R: a local version of Java is
## downloaded so that the user doesn't need to install Java, JAVA_HOME is
## set, and rJava is initiated.
##
## For purposes of these example scripts, we will assume that in RStudio one
## has loaded the py-tetrad directory as the project, so that the project
## directory is the py-tetrad/pytetrad directory. For your own scripts, these
## paths can be adjusted.
##

if (!requireNamespace("here", quietly = TRUE)) {
  install.packages("here")
}

library(here)
project_root <- here()
setwd(project_root)

print(project_root)

## Install the version of Java I want locally. Set the JAVA_HOME environment
## variables for it so rJava will know to use it.

source("pytetrad/R/my_functions.R")
source("pytetrad/R/TetradSearch.R")

java_home <- install_local_java(java_dir = "~/local/java/jdk-21.0.12.jdk")
set_java_home(java_home)

if (!requireNamespace("rJava", quietly = TRUE)) {
  install.packages("rJava")
}

library(rJava)

.jinit()
.jaddClassPath("pytetrad/resources/tetrad-current.jar")

print("========== MIXED DATA: AUTO MPG =========")

data <- read.table("pytetrad/resources/auto-mpg.data.mixed.max.3.categories.txt", header = TRUE)

## 'origin' is a code for where the car was made, so it is discrete: make it
## a factor. The other columns are measurements: make them all 'numeric',
## since some of them are read as integer columns.
continuous <- setdiff(names(data), "origin")
data[continuous] <- lapply(data[continuous], as.numeric)
data$origin <- factor(data$origin)

ts <- TetradSearch$new(data)

## Where and when a car was made come first, then how it was built, then how
## it performs.
for (name in c("origin", "modelyear")) ts$add_to_tier(1, name)
for (name in c("cylinders", "displacement", "horsepower", "weight")) ts$add_to_tier(2, name)
for (name in c("acceleration", "mpg")) ts$add_to_tier(3, name)

## A score for mixed data, and BOSS.
ts$use_degenerate_gaussian_score(penalty_discount = 2)
ts$run_boss()
ts$print_graph()

## Check the graph against the data with a test for mixed data. The test for
## the Markov checker is set apart from the test for searching.
ts$use_conditional_gaussian_test(use_for_mc = TRUE)
mc <- ts$markov_check(ts$get_java())

## A small p value says that the independence claims of the graph do not all
## hold in the data.
cat("Markov check: Anderson-Darling p =", mc$ad_ind, "; fraction of tests dependent =", mc$frac_dep_ind,
    "; tests =", mc$num_tests_ind, "\n")

## Adjustment sets for the effect of weight on mpg in that graph. With Henckel
## pruning, variables a set does not need are dropped from it; with
## o_set_compatible, the sets are drawn from the candidates for the O-set.
sets <- ts$get_adjustment_sets(ts$get_java(), "weight", "mpg", graph_type = "CPDAG")
invisible(ts$print_adjustment_sets(sets))
sets <- ts$get_adjustment_sets(ts$get_java(), "weight", "mpg", graph_type = "CPDAG",
                               henckel_pruning = TRUE, o_set_compatible = TRUE)
invisible(ts$print_adjustment_sets(sets))

print("========== DISCRETE DATA ================")

data <- read.table("pytetrad/resources/sample_discrete.txt", header = TRUE)

## Every column is a code, read as an integer column. Make each a factor.
data[] <- lapply(data, factor)

ts <- TetradSearch$new(data)

## A score for discrete data, with BOSS.
ts$use_bdeu(sample_prior = 10, structure_prior = 0)
ts$run_boss()
ts$print_graph()

## A test for discrete data, with PC.
ts$use_chi_square(alpha = 0.01)
invisible(ts$run_pc())
ts$print_graph()
