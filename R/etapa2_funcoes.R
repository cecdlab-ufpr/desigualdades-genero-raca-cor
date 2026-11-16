# =====================================================================
# Etapa 2 - funções e configuração comuns (usado pelos scripts etapa2_*.R)
# Foco: GÊNERO e RAÇA/COR (desfechos FEM e PPI), cursos presenciais do PR, 2012-2022
#   FEM = mulheres / total de estudantes
#   PPI = pretos+pardos+indígenas / (total - sem declaração de cor/raça)
# Pré-requisito: sql/04a e sql/04b executados no DBeaver (schema "etapa2").
# =====================================================================
suppressPackageStartupMessages({
  library(DBI); library(dplyr); library(tidyr); library(purrr); library(readr)
  library(ggplot2); library(segmented); library(trend)
})

select <- dplyr::select   # segmented carrega MASS, cuja select() mascara a do dplyr
pasta_projeto <- if (dir.exists("sql") && dir.exists("R")) getwd() else
  "C:/Users/mathe/Downloads/BASE_TRABALHO"
pasta_saida <- file.path(pasta_projeto, "saidas", "etapa2")
dir.create(pasta_saida, recursive = TRUE, showWarnings = FALSE)

ANO_BASE <- 2012; ANO_FIM <- 2022; ANO_INTERV <- 2020   # ITS: pandemia

conectar <- function() {
  senha <- Sys.getenv("PGPASSWORD")
  if (senha == "" && requireNamespace("rstudioapi", quietly = TRUE) && rstudioapi::isAvailable())
    senha <- rstudioapi::askForPassword("Senha do usuário postgres")
  # sem senha: o libpq tenta o arquivo pgpass.conf (%APPDATA%/postgresql)
  args <- list(RPostgres::Postgres(), host = "localhost", port = 5432,
               dbname = "inep", user = "postgres", bigint = "numeric")
  if (senha != "") args$password <- senha
  do.call(dbConnect, args)
}

# Desfechos: numerador e denominador no painel curso x ano e nas séries
# (e rótulos). Para PPI o denominador é o total de declarados (*_decl).
desfechos <- tribble(
  ~id,        ~grupo,   ~etapa,         ~num,       ~den,        ~tx,
  "fem_ing",  "Feminino", "Ingressantes", "ing_fem",  "ing_tot",   "tx_ing_fem",
  "fem_mat",  "Feminino", "Matriculados", "mat_fem",  "mat_tot",   "tx_mat_fem",
  "fem_conc", "Feminino", "Concluintes",  "conc_fem", "conc_tot",  "tx_conc_fem",
  "ppi_ing",  "PPI",      "Ingressantes", "ing_ppi",  "ing_decl",  "tx_ing_ppi",
  "ppi_mat",  "PPI",      "Matriculados", "mat_ppi",  "mat_decl",  "tx_mat_ppi",
  "ppi_conc", "PPI",      "Concluintes",  "conc_ppi", "conc_decl", "tx_conc_ppi"
)

apc <- function(b) 100 * (exp(b) - 1)

salvar <- function(x, nome, con = NULL) {
  write_csv2(x, file.path(pasta_saida, paste0(nome, ".csv")))
  if (!is.null(con))
    dbWriteTable(con, Id(schema = "etapa2", table = paste0("res_", nome)),
                 as.data.frame(x), overwrite = TRUE)
  invisible(x)
}

tema <- theme_minimal(base_size = 12) +
  theme(plot.title = element_text(face = "bold"), legend.position = "bottom",
        panel.grid.minor = element_blank())
fonte <- "Fonte: INEP, Censo da Educação Superior 2012–2022 (cursos presenciais, PR). Elaboração própria."

# ---------------------------------------------------------------------
# Joinpoint (Poisson com offset, quasi) para uma série anual agregada.
# Regras (NCI, 11 anos): no máximo 1 joinpoint e >= 3 anos em cada segmento.
# O joinpoint só é adotado se davies.test (p < 0,05) e o teste F quasi (p < 0,05) o indicarem.
# AAPC = média ponderada das inclinações (peso = anos de cada segmento).
# ---------------------------------------------------------------------
joinpoint <- function(df, num, den, min_pts = 3) {
  df <- df |> filter(.data[[den]] > 0) |> arrange(ano) |> mutate(ano_c = ano - ANO_BASE)
  if (nrow(df) < 6 || sum(df[[num]]) == 0) return(tibble())
  f  <- as.formula(paste0(num, " ~ ano_c + offset(log(", den, "))"))
  m0 <- glm(f, family = quasipoisson, data = df)
  b0 <- coef(m0)[["ano_c"]]; se0 <- sqrt(vcov(m0)["ano_c", "ano_c"])
  p0 <- summary(m0)$coefficients["ano_c", 4]
  out <- tibble(n_anos = nrow(df),
                APC_periodo = apc(b0), APC_periodo_inf = apc(b0 - 1.96 * se0),
                APC_periodo_sup = apc(b0 + 1.96 * se0), p_tendencia = p0,
                p_davies = NA_real_, p_F_joinpoint = NA_real_, joinpoint = NA_real_,
                APC1 = NA_real_, APC1_inf = NA_real_, APC1_sup = NA_real_,
                APC2 = NA_real_, APC2_inf = NA_real_, APC2_sup = NA_real_,
                AAPC = apc(b0), AAPC_inf = apc(b0 - 1.96 * se0), AAPC_sup = apc(b0 + 1.96 * se0),
                modelo = "1 segmento")
  dv <- tryCatch(davies.test(m0, ~ano_c)$p.value, error = function(e) NA_real_)
  out$p_davies <- dv
  if (is.na(dv) || dv >= 0.05) return(out)
  m1 <- tryCatch(suppressWarnings(segmented(m0, seg.Z = ~ano_c, npsi = 1)),
                 error = function(e) NULL)
  if (is.null(m1) || is.null(m1$psi)) return(out)
  # davies.test ignora a sobredispersão: confirma-se com teste F (quasi) entre 1 e 2 segmentos
  pF <- tryCatch(anova(m0, m1, test = "F")[["Pr(>F)"]][2], error = function(e) NA_real_)
  out$p_F_joinpoint <- pF
  if (is.na(pF) || pF >= 0.05) return(out)
  psi <- m1$psi[1, "Est."]; ini <- min(df$ano_c); fim <- max(df$ano_c)
  if (psi < ini + min_pts - 1 || psi > fim - min_pts + 1) return(out)  # segmento curto demais
  s <- slope(m1)$ano_c
  nm <- c("ano_c", "U1.ano_c"); w2 <- (fim - psi) / (fim - ini)
  g <- c(1, w2); V <- vcov(m1)[nm, nm]; b <- sum(g * coef(m1)[nm]); se <- sqrt(drop(t(g) %*% V %*% g))
  out |> mutate(joinpoint = psi + ANO_BASE,
                APC1 = apc(s[1, 1]), APC1_inf = apc(s[1, 4]), APC1_sup = apc(s[1, 5]),
                APC2 = apc(s[2, 1]), APC2_inf = apc(s[2, 4]), APC2_sup = apc(s[2, 5]),
                AAPC = apc(b), AAPC_inf = apc(b - 1.96 * se), AAPC_sup = apc(b + 1.96 * se),
                modelo = "1 joinpoint")
}

# Mann-Kendall e inclinação de Sen para um vetor ordenado no tempo
mann_kendall <- function(x) {
  x <- x[!is.na(x)]
  if (length(x) < 5 || length(unique(x)) < 2) return(tibble())
  r <- mk.test(x); s <- sens.slope(x)
  tibble(n = length(x), tau = unname(r$estimates[["tau"]]), p_mk = r$p.value,
         sen_por_ano = unname(s$estimates[[1]]))
}

# Rótulo de significância para tabelas
estrelas <- function(p) cut(p, c(-Inf, .001, .01, .05, .1, Inf), c("***", "**", "*", ".", ""))

# Rótulo curto de mesorregião para gráficos ("Norte Pioneiro Paranaense" -> "Norte Pioneiro")
curto <- function(x) sub(" Paranaense$", "", x)
