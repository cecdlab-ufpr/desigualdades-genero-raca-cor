# =====================================================================
# Relatório final - copia para relatorio/figuras/ as figuras usadas no LaTeX, com nomes sem
# acentos (o pdflatex não lida bem com acentos em nomes de arquivo). Rodar na raiz do projeto.
# =====================================================================
pasta <- if (dir.exists("saidas")) getwd() else "."
dest <- file.path(pasta, "relatorio", "figuras"); dir.create(dest, recursive = TRUE, showWarnings = FALSE)
f1 <- list.files(file.path(pasta, "saidas", "figuras"), pattern = "[.]png$", full.names = TRUE)
f2 <- list.files(file.path(pasta, "saidas", "etapa2"), pattern = "^fig_.*[.]png$", full.names = TRUE)
f2 <- f2[!grepl("dharma", f2)]                                  # figuras antigas do DHARMa (substituídas)
sem_acento <- function(x) gsub("ã", "a", gsub("õ", "o", gsub("ç", "c", gsub("é", "e", gsub("ê", "e", gsub("í", "i", x))))))
ok <- file.copy(c(f1, f2), file.path(dest, sem_acento(basename(c(f1, f2)))), overwrite = TRUE)
cat(sum(ok), "figuras copiadas para", dest, "\n")
