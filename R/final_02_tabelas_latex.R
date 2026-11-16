# =====================================================================
# Relatório final - gera as tabelas do relatório em LaTeX (relatorio/tabelas/*.tex)
# Lê o banco (schemas item1, relatorio e etapa2) e os CSV de saidas/etapa2.
# Formato: Normas de Apresentação Tabular do IBGE (sem linhas verticais; fios no topo, após o
# cabeçalho e na base). Decimal com vírgula e milhar com ponto; "..." = dado não disponível.
# Os envelopes (\begin{table}, título, fonte) ficam nos capítulos; aqui só o \begin{tabular}.
# Rodar na raiz do projeto: source("R/final_02_tabelas_latex.R")
# =====================================================================
source(if (file.exists("R/etapa2_funcoes.R")) "R/etapa2_funcoes.R" else "C:/Users/mathe/Downloads/BASE_TRABALHO/R/etapa2_funcoes.R")
con <- conectar(); on.exit(dbDisconnect(con), add = TRUE)
dir_tab <- file.path(pasta_projeto, "relatorio", "tabelas"); dir.create(dir_tab, recursive = TRUE, showWarnings = FALSE)
q <- function(sql) dbGetQuery(con, sql) |> as_tibble()
csv <- function(f) suppressMessages(read_csv2(file.path(pasta_saida, f), show_col_types = FALSE))

# ---------- formatação ----------
esc <- function(x) { x <- as.character(x); x <- gsub("\\", "\\textbackslash{}", x, fixed = TRUE)
  for (ch in c("&", "%", "$", "#", "_", "{", "}")) x <- gsub(ch, paste0("\\", ch), x, fixed = TRUE)
  x <- gsub("~", "\\textasciitilde{}", x, fixed = TRUE); x <- gsub("^", "\\textasciicircum{}", x, fixed = TRUE); x }
fnum <- function(x, d = 0) ifelse(is.na(x), "...", gsub("-", "\u2212", formatC(round(as.numeric(x), d), format = "f", digits = d, big.mark = ".", decimal.mark = ","), fixed = TRUE))
fsgn <- function(x, d = 1) ifelse(is.na(x), "...", ifelse(x > 0, paste0("+", fnum(x, d)), fnum(x, d)))
fp <- function(p) ifelse(is.na(p), "...", ifelse(p < 0.001, "$<$0,001", fnum(p, 3)))
fic <- function(a, l, u, d = 2, sg = TRUE) ifelse(is.na(a), "...", paste0(if (sg) fsgn(a, d) else fnum(a, d), " (", fnum(l, d), "; ", fnum(u, d), ")"))
curto <- function(x) sub(" Paranaense$", "", x)
nome <- c(fem_ing = "Feminino, ingressantes", fem_mat = "Feminino, matriculados", fem_conc = "Feminino, concluintes",
          ppi_ing = "PPI, ingressantes", ppi_mat = "PPI, matriculados", ppi_conc = "PPI, concluintes")

# data.frame de caracteres -> \begin{tabular}; align: vetor de l/c/r; grupos de cabeçalho opcionais
tabular <- function(df, arquivo, cab, align = NULL, long = FALSE, tamanho = "\\small", negrito_linhas = integer(0), titulo = "", rotulo = "") {
  df <- as.data.frame(lapply(df, as.character), stringsAsFactors = FALSE)
  stopifnot(ncol(df) == length(cab))
  if (is.null(align)) align <- c("l", rep("r", ncol(df) - 1))
  corpo <- apply(df, 1, function(r) paste(r, collapse = " & "))
  if (length(negrito_linhas)) corpo[negrito_linhas] <- paste0("\\textbf{", sub(" & .*", "", corpo[negrito_linhas]), "}", sub("^[^&]*", "", corpo[negrito_linhas]))
  linhas <- paste0(corpo, " \\\\")
  env <- if (long) "longtable" else "tabular"
  cabeca <- paste0(paste(cab, collapse = " & "), " \\\\")
  out <- if (long) c(tamanho, paste0("\\begin{longtable}{", paste(align, collapse = ""), "}"), paste0("\\caption{", titulo, "}\\label{", rotulo, "}\\\\"), "\\toprule", cabeca, "\\midrule", "\\endfirsthead",
                     "\\toprule", cabeca, "\\midrule", "\\endhead", "\\bottomrule", "\\endfoot", linhas, "\\end{longtable}", "\\normalsize")
         else c(tamanho, paste0("\\begin{tabular}{", paste(align, collapse = ""), "}"), "\\toprule", cabeca, "\\midrule", linhas, "\\bottomrule", "\\end{tabular}", "\\normalsize")
  writeLines(out, file.path(dir_tab, paste0(arquivo, ".tex")), useBytes = FALSE)
  invisible(df)
}
H <- \(...) paste0("\\textbf{", c(...), "}")

# =====================================================================
# Parte 1: descrição (banco)
# =====================================================================
r01 <- q("SELECT * FROM relatorio.r01_caracterizacao_ano ORDER BY ano")
tabular(transmute(r01, a = ano, b = fnum(registros), c = fnum(cursos), d = fnum(ies), e = fnum(municipios_com_oferta), f = fnum(ingressantes), g = fnum(matriculas), h = fnum(concluintes)),
        "tab_caracterizacao", H("Ano", "Registros", "Cursos", "IES", "Municípios", "Ingressantes", "Matrículas", "Concluintes"))

g1 <- q("SELECT * FROM item1.t11_ingressantes_genero ORDER BY ano"); g2 <- q("SELECT * FROM item1.t12_concluintes_genero ORDER BY ano")
cel <- \(n, p) paste0(fnum(n), " (", fnum(p, 1), ")")
tabular(tibble(a = g1$ano, b = cel(g1$feminino_n, g1$feminino_pct), c = cel(g1$masculino_n, g1$masculino_pct), d = fnum(g1$total_n),
               e = cel(g2$feminino_n, g2$feminino_pct), f = cel(g2$masculino_n, g2$masculino_pct), g = fnum(g2$total_n)),
        "tab_genero", H("Ano", "Ingr. fem. (\\%)", "Ingr. masc. (\\%)", "Ingr. total", "Concl. fem. (\\%)", "Concl. masc. (\\%)", "Concl. total"), tamanho = "\\footnotesize")

rc <- bind_rows(q("SELECT * FROM item1.t13_ingressantes_raca"), q("SELECT * FROM item1.t14_concluintes_raca")) |> filter(ano %in% c(2012, 2022))
lin <- function(et, ano_) { d <- rc |> filter(etapa == et, ano == ano_); decl <- d$total_n - d$nao_declarada_n
  tibble(cat = c("Branca", "Preta", "Parda", "Amarela", "Indígena", "PPI (preta + parda + indígena)", "Sem declaração"),
         n = c(d$branca_n, d$preta_n, d$parda_n, d$amarela_n, d$indigena_n, d$ppi_n, d$nao_declarada_n),
         p = c(d$branca_n, d$preta_n, d$parda_n, d$amarela_n, d$indigena_n, d$ppi_n, NA) / decl * 100) }
ets <- unique(rc$etapa); stopifnot(length(ets) == 2)
tr <- bind_cols(lin(ets[1], 2012), lin(ets[1], 2022)[, -1], lin(ets[2], 2012)[, -1], lin(ets[2], 2022)[, -1], .name_repair = "minimal")
tabular(tibble(c = tr[[1]], a = fnum(tr[[2]]), b = fnum(tr[[3]], 1), c2 = fnum(tr[[4]]), d = fnum(tr[[5]], 1), e = fnum(tr[[6]]), f = fnum(tr[[7]], 1), g = fnum(tr[[8]]), h = fnum(tr[[9]], 1)),
        "tab_raca", H("Raça/cor", "n", "\\% decl.", "n", "\\% decl.", "n", "\\% decl.", "n", "\\% decl."), tamanho = "\\footnotesize")

t17 <- q("SELECT * FROM item1.t17_sintese_2012_2022")
tabular(transmute(t17, a = etapa, b = categoria, c = fnum(n_2012), d = fnum(n_2022), e = fsgn(100 * (n_2022 / n_2012 - 1), 1), f = fnum(pct_2012, 1), g = fnum(pct_2022, 1), h = fsgn(dif_pp, 1)),
        "tab_sintese", H("Estudantes", "Categoria", "n 2012", "n 2022", "Var. \\%", "\\% 2012", "\\% 2022", "Dif. p.p."), align = c("l", "l", rep("r", 6)), long = TRUE, tamanho = "\\footnotesize",
        titulo = "Síntese de 2012 e 2022 por categoria de gênero e de raça/cor", rotulo = "tab:sintese")

r11 <- q("SELECT * FROM relatorio.r11_serie_temporal ORDER BY etapa, ano")
for (et in unique(r11$etapa)) { d <- filter(r11, etapa == et); tag <- tolower(substr(gsub("[^A-Za-z]", "", iconv(et, to = "ASCII//TRANSLIT")), 1, 4))
  tabular(transmute(d, a = ano, b = fnum(total), c = fsgn(var_pct_ano_anterior, 1), d = fnum(indice_2012_100, 1), e = fnum(pct_fem, 1), f = fnum(pct_ppi_decl, 1), g = fnum(pct_cor_nd, 1)),
          paste0("tab_serie_", tag), H("Ano", "Total", "Var. \\% anual", "Índice (2012 = 100)", "\\% feminino", "\\% PPI (decl.)", "\\% sem decl."), tamanho = "\\footnotesize") }
cat("Séries geradas para:", paste(unique(r11$etapa), collapse = ", "), "\n")
r11b <- q("SELECT * FROM relatorio.r11b_tendencia")
tabular(transmute(r11b, a = etapa, b = fnum(tendencia_total_por_ano), c = fnum(r2_total, 2), d = fsgn(tendencia_pp_fem_por_ano, 2), e = fnum(r2_fem, 2), f = fsgn(tendencia_pp_ppi_decl_por_ano, 2), g = fnum(r2_ppi_decl, 2), h = fsgn(taxa_media_anual_pct, 1)),
        "tab_tendencia", H("Estudantes", "Total (alunos/ano)", "R$^2$", "\\% fem. (p.p./ano)", "R$^2$", "\\% PPI (p.p./ano)", "R$^2$", "Taxa média (\\%/ano)"), tamanho = "\\footnotesize")

ra <- q("SELECT * FROM relatorio.r06b_area WHERE ing_2012 IS NOT NULL ORDER BY pct_fem_2022 DESC")
tabular(transmute(ra, a = area_geral, b = fnum(ing_2012), c = fnum(ing_2022), d = fsgn(var_pct, 1), e = fnum(pct_fem_2012, 1), f = fnum(pct_fem_2022, 1), g = fnum(pct_ppi_decl_2012, 1), h = fnum(pct_ppi_decl_2022, 1)),
        "tab_area", H("Área geral (CINE)", "Ingr. 2012", "Ingr. 2022", "Var. \\%", "\\% fem. 2012", "\\% fem. 2022", "\\% PPI 2012", "\\% PPI 2022"), align = c("L{4.6cm}", rep("r", 7)), tamanho = "\\footnotesize")
rd <- q("SELECT * FROM relatorio.r06a_rede WHERE ano IN (2012, 2022) ORDER BY ano, rede DESC")
tabular(transmute(rd, a = ano, b = rede, c = fnum(ing), d = fnum(pct_ing_do_ano, 1), e = fnum(ing_pct_fem, 1), f = fnum(ing_pct_ppi_decl, 1), g = fnum(ing_pct_cor_nd, 1)),
        "tab_rede", H("Ano", "Rede", "Ingressantes", "\\% do total", "\\% feminino", "\\% PPI (decl.)", "\\% sem decl."), align = c("l", "l", rep("r", 5)))
rm_ <- q("SELECT * FROM relatorio.r06c_mesorregiao ORDER BY ing_2022 DESC")
tabular(transmute(rm_, a = mesorregiao, b = fnum(ing_2012), c = fnum(ing_2022), d = fsgn(var_pct, 1), e = fnum(pct_fem_2022, 1), f = fnum(pct_ppi_decl_2012, 1), g = fnum(pct_ppi_decl_2022, 1), h = fnum(pct_cor_nd_2022, 1)),
        "tab_meso", H("Mesorregião", "Ingr. 2012", "Ingr. 2022", "Var. \\%", "\\% fem. 2022", "\\% PPI 2012", "\\% PPI 2022", "\\% sem decl. 2022"), align = c("L{3.4cm}", rep("r", 7)), tamanho = "\\footnotesize")

m1 <- q("SELECT * FROM relatorio.r05a_medidas_curso WHERE ano IN (2012, 2022)") |> transmute(ind = esc(paste0(indicador, " (por curso)")), ano, n, media, mediana, q1, q3, dp = desvio_padrao, cv = cv_pct)
m2 <- q("SELECT * FROM relatorio.r05b_medidas_municipio WHERE ano IN (2012, 2022) ORDER BY ordem") |> transmute(ind = esc(paste0(indicador, " (por município)")), ano, n = municipios, media, mediana, q1, q3, dp = desvio_padrao, cv = cv_pct)
mm <- bind_rows(m1, m2)
tabular(transmute(mm, a = ind, b = ano, c = fnum(n), d = fnum(media, 1), e = fnum(mediana, 1), f = fnum(q1, 1), g = fnum(q3, 1), h = fnum(dp, 1), i = fnum(cv, 0)),
        "tab_medidas", H("Indicador", "Ano", "n", "Média", "Mediana", "Q1", "Q3", "Desv. pad.", "CV (\\%)"), align = c("L{5.2cm}", rep("r", 8)), long = TRUE, tamanho = "\\footnotesize",
        titulo = "Medidas-resumo de ingressantes por curso e por município, 2012 e 2022", rotulo = "tab:medidas")
rcn <- q("SELECT * FROM relatorio.r12a_concentracao WHERE ano IN (2012, 2022) ORDER BY ano")
tabular(transmute(rcn, a = ano, b = fnum(municipios_com_ingressantes), c = fnum(municipios_sem_ingressantes), d = maior_municipio, e = fnum(pct_maior, 1), f = fnum(pct_5_maiores, 1), g = fnum(pct_10_maiores, 1), h = fnum(hhi)),
        "tab_concentracao", H("Ano", "Com ingr.", "Sem ingr.", "Maior município", "\\% do maior", "\\% 5 maiores", "\\% 10 maiores", "HHI"), align = c("l", "r", "r", "l", rep("r", 4)))
tp <- q("SELECT * FROM relatorio.r12b_variacao_municipal ORDER BY ing_total_2022 DESC LIMIT 10")
tabular(transmute(tp, a = no_municipio, b = curto(no_mesorregiao), c = fnum(ing_total_2012), d = fnum(ing_total_2022), e = fsgn(var_pct, 1), f = fnum(ing_pct_fem_2022, 1), g = fnum(ing_pct_ppi_decl_2022, 1)),
        "tab_top10", H("Município", "Mesorregião", "Ingr. 2012", "Ingr. 2022", "Var. \\%", "\\% fem. 2022", "\\% PPI 2022"), align = c("l", "l", rep("r", 5)), tamanho = "\\footnotesize")

# =====================================================================
# Parte 2: métodos explicáveis
# =====================================================================
va <- q("SELECT * FROM etapa2.validacao_painel ORDER BY ordem")
tabular(transmute(va, a = ordem, b = esc(checagem), c = fnum(resultado)), "tab_validacao", H("N.º", "Verificação do painel", "Resultado"), align = c("r", "l", "r"))

d1 <- csv("01_descritiva_series.csv") |> filter(nivel == "Paraná")
tabular(transmute(d1, a = ano, b = fnum(tx_ing_fem, 1), c = fnum(tx_mat_fem, 1), d = fnum(tx_conc_fem, 1), e = fnum(tx_ing_ppi, 1), f = fnum(tx_mat_ppi, 1), g = fnum(tx_conc_ppi, 1), h = fnum(razao_conc_ing4, 3)),
        "tab_taxas_pr", H("Ano", "Fem. ingr.", "Fem. mat.", "Fem. conc.", "PPI ingr.", "PPI mat.", "PPI conc.", "Concl.$_t$/ingr.$_{t-4}$"), tamanho = "\\footnotesize")

jp <- csv("02_joinpoint.csv"); mk <- csv("02_mann_kendall.csv")
jpp <- jp |> filter(nivel == "Paraná") |> mutate(ord = match(desfecho, names(nome))) |> arrange(ord) |> left_join(filter(mk, grupo_nome == "Paraná") |> select(desfecho, tau, p_mk), by = "desfecho")
tabular(transmute(jpp, a = nome[desfecho], b = fic(APC_periodo, APC_periodo_inf, APC_periodo_sup), c = ifelse(is.na(joinpoint), "...", as.character(round(joinpoint))), d = ifelse(is.na(joinpoint), "...", fsgn(APC1, 1)),
                  e = ifelse(is.na(joinpoint), "...", fsgn(APC2, 1)), f = fic(AAPC, AAPC_inf, AAPC_sup), g = fnum(tau, 2), h = fp(p_mk)),
        "tab_jp", H("Desfecho", "APC do período (IC95\\%)", "Joinpoint", "APC antes", "APC depois", "AAPC (IC95\\%)", "$\\tau$", "$p$"), align = c("l", rep("r", 7)), tamanho = "\\scriptsize")
jg <- csv("02_joinpoint.csv") |> filter(nivel != "Paraná", etapa == "Matriculados") |> mutate(ord = match(desfecho, names(nome))) |> arrange(ord, nivel, desc(AAPC))
tabular(transmute(jg, a = c(fem_mat = "Feminino", ppi_mat = "PPI")[desfecho], b = nivel, c = curto(grupo_nome), d = fic(AAPC, AAPC_inf, AAPC_sup), e = ifelse(is.na(joinpoint), "...", as.character(round(joinpoint)))),
        "tab_jp_grupos", H("Desfecho (matrículas)", "Nível", "Grupo", "AAPC (IC95\\%)", "Joinpoint"), align = c("L{1.9cm}", "L{1.9cm}", "L{5.0cm}", "r", "r"), long = TRUE, tamanho = "\\scriptsize",
        titulo = "AAPC das matrículas por grupo (Joinpoint), 2012--2022", rotulo = "tab:jpgrupos")

ia <- csv("03_its_agregada.csv") |> filter(termo %in% c("pos", "tempo_pos")) |> mutate(ord = match(desfecho, names(nome))) |> arrange(ord, termo)
tabular(transmute(ia, a = nome[desfecho], b = ifelse(termo == "pos", "Mudança de nível", "Mudança de inclinação"), c = fic(RR, IC95_inf, IC95_sup, 3, FALSE), d = fp(p), e = fnum(acf_lag1, 2), f = fnum(dispersao, 1)),
        "tab_its_agregada", H("Desfecho", "Termo", "RR (IC95\\%)", "$p$", "ACF (lag 1)", "Dispersão"), align = c("l", "l", "r", "r", "r", "r"), tamanho = "\\footnotesize")

aic <- csv("04_glmm_aic.csv") |> mutate(ord = match(desfecho, names(nome))) |> arrange(ord, modelo)
tabular(transmute(aic, a = nome[desfecho], b = modelo, c = fnum(AIC), d = fnum(BIC), e = ifelse(converge, "sim", "não")), "tab_aic", H("Desfecho", "Modelo", "AIC", "BIC", "Convergiu"), align = c("l", "l", "r", "r", "c"))
dg <- csv("04_glmm_diagnostico.csv") |> filter(grepl("final", modelo)) |> mutate(ord = match(desfecho, names(nome))) |> arrange(ord)
tabular(transmute(dg, a = nome[desfecho], b = fp(dispersao_p), c = fp(zeros_p), d = fp(uniformidade_p), e = fp(outliers_p)), "tab_diag", H("Desfecho", "Dispersão", "Zeros", "Uniformidade", "Atípicos"), align = c("l", rep("r", 4)))
lr <- csv("04_glmm_lrt.csv") |> mutate(ord = match(desfecho, names(nome))) |> arrange(ord)
tabular(transmute(lr, a = nome[desfecho], b = teste, c = fnum(Df), d = fnum(Chisq, 1), e = fp(`Pr(>Chisq)`)), "tab_lrt", H("Desfecho", "Interação testada", "gl", "$\\chi^2$", "$p$"), align = c("l", "l", "r", "r", "r"))
ip <- csv("04_glmm_its.csv") |> mutate(ord = match(desfecho, names(nome))) |> arrange(ord)
tabular(transmute(ip, a = nome[desfecho], b = c(ano_c = "Ano (inclinação pré-2020)", pos2020 = "Mudança de nível em 2020", tempo_pos2020 = "Mudança de inclinação")[term],
                  c = fic(estimate, conf.low, conf.high, 3, FALSE), d = fp(p.value)), "tab_its_painel", H("Desfecho", "Termo", "Razão (IC95\\%)", "$p$"), align = c("l", "l", "r", "r"), tamanho = "\\footnotesize")
se <- csv("04_glmm_sensibilidade.csv") |> filter(term == "ano_c") |> mutate(ord = match(desfecho, names(nome))) |> arrange(ord)
tabular(transmute(se, a = nome[desfecho], b = fnum(irr_ano_sem_ajuste, 3), c = fic(estimate, conf.low, conf.high, 3, FALSE), d = fp(p.value)), "tab_sens", H("Desfecho", "Razão anual sem ajuste", "Com ajuste (IC95\\%)", "$p$"), align = c("l", "r", "r", "r"))
ic1 <- csv("04_glmm_icc.csv") |> filter(startsWith(desfecho, "ppi")); ic2 <- csv("04_glmm_icc_binomial.csv"); vv <- csv("04_glmm_variancias.csv")
tabular(bind_rows(
  tibble(a = nome[ic1$desfecho], b = fnum(ic1$ICC_adjusted, 3), c = fnum(ic1$ICC_unadjusted, 3), d = "Binomial negativa"),
  tibble(a = nome[ic2$desfecho], b = fnum(ic2$icc_curso_no_municipio, 3), c = fnum(ic2$icc_municipio, 6), d = "Binomial (variância latente)")),
  "tab_icc", H("Desfecho", "ICC ajustado (município + curso)", "ICC município", "Modelo"), align = c("l", "r", "r", "l"), tamanho = "\\footnotesize")
tabular(transmute(vv, a = nome[desfecho], b = esc(termo), c = fnum(variancia, 4)), "tab_variancias", H("Desfecho", "Efeito aleatório", "Variância"), align = c("l", "l", "r"), tamanho = "\\footnotesize")
ap <- csv("04_glmm_apc.csv") |> mutate(ord = match(desfecho, names(nome)), fator = c(area = "Área", mesorregiao = "Mesorregião")[fator]) |> arrange(ord, fator, desc(APC))
tabular(transmute(ap, a = nome[desfecho], b = fator, c = curto(nivel), d = fic(APC, APC_inf, APC_sup), e = fp(p)), "tab_apc_glmm", H("Desfecho", "Nível", "Grupo", "APC (\\%/ano; IC95\\%)", "$p$"), align = c("L{3.3cm}", "L{1.9cm}", "L{4.2cm}", "r", "r"), long = TRUE, tamanho = "\\scriptsize",
        titulo = "APC por área e mesorregião estimada pelos modelos mistos finais", rotulo = "tab:apcglmm")

de <- csv("05_desigualdade.csv") |> filter(ano %in% c(2012, 2022)) |> mutate(ord = match(desfecho, names(nome))) |> arrange(ord, ano)
tabular(transmute(de, a = nome[desfecho], b = ano, c = fnum(theil, 4), d = fnum(pct_entre, 1), e = fnum(gini, 3), f = fnum(cv_pond, 3)), "tab_desig", H("Desfecho", "Ano", "Theil", "\\% entre mesorregiões", "Gini", "CV ponderado"), align = c("l", "r", "r", "r", "r", "r"), tamanho = "\\footnotesize")
dt <- csv("05_desigualdade_tendencia.csv") |> mutate(ord = match(desfecho, names(nome)), indice = c(theil = "Theil", gini = "Gini", cv_pond = "CV ponderado")[indice]) |> arrange(ord, indice)
tabular(transmute(dt, a = nome[desfecho], b = indice, c = fnum(tau, 2), d = fp(p_mk), e = fsgn(sen_por_ano, 4)), "tab_desig_tend", H("Desfecho", "Índice", "$\\tau$", "$p$", "Inclinação de Sen"), align = c("l", "l", "r", "r", "r"), tamanho = "\\footnotesize")
fd <- csv("05_fem_dispersao_municipal.csv") |> filter(ano %in% c(2012, 2022)) |> arrange(etapa, ano)
tabular(transmute(fd, a = etapa, b = ano, c = fnum(n_mun_30), d = fnum(pct_pr, 1), e = fnum(mediana, 1), f = fnum(q1, 1), g = fnum(q3, 1), h = fnum(dp, 1), i = fnum(minimo, 1), j = fnum(maximo, 1)),
        "tab_fem_disp", H("Estudantes", "Ano", "Municípios", "\\% PR", "Mediana", "Q1", "Q3", "Desv. pad.", "Mín.", "Máx."), align = c("l", rep("r", 9)), tamanho = "\\footnotesize")
rr <- csv("05_razao_representacao.csv") |> filter(ano %in% c(2012, 2022)) |>
  select(mesorregiao, ano, pct_ppi_pop, pct_ppi_mat, rr_mat, pct_fem_pop, pct_fem_mat, rr_fem_mat) |> pivot_wider(names_from = ano, values_from = c(pct_ppi_mat, rr_mat, pct_fem_mat, rr_fem_mat)) |>
  mutate(ord = ifelse(mesorregiao == "Paraná", 0, 1)) |> arrange(ord, desc(rr_mat_2022))
tabular(transmute(rr, a = curto(mesorregiao), b = fnum(pct_ppi_pop, 1), c = fnum(rr_mat_2012, 2), d = fnum(rr_mat_2022, 2), e = fnum(pct_fem_pop, 1), f = fnum(rr_fem_mat_2012, 2), g = fnum(rr_fem_mat_2022, 2)),
        "tab_rr", H("Mesorregião", "\\% PPI pop.", "RR PPI 2012", "RR PPI 2022", "\\% mulheres pop.", "RR fem. 2012", "RR fem. 2022"), tamanho = "\\footnotesize", negrito_linhas = 1)
mo <- csv("06_moran.csv")
tabular(transmute(mo, a = esc(indicador), b = ano, c = fnum(municipios), d = fnum(i_moran, 3), e = fp(p_valor)), "tab_moran", H("Indicador", "Ano", "Municípios", "$I$ de Moran", "$p$"), align = c("l", "r", "r", "r", "r"))
li <- csv("06_lisa_resumo.csv") |> pivot_wider(names_from = cluster, values_from = municipios, values_fill = 0) |> arrange(indicador, ano)
cols_l <- intersect(c("Alto-Alto", "Baixo-Baixo", "Alto-Baixo", "Baixo-Alto", "Não significativo"), names(li))
tabular(bind_cols(tibble(a = esc(li$indicador), b = li$ano), as_tibble(lapply(li[cols_l], fnum))), "tab_lisa", H("Indicador", "Ano", cols_l), align = c("l", rep("r", 1 + length(cols_l))), tamanho = "\\footnotesize")
cat("Tabelas geradas em", dir_tab, ":", length(list.files(dir_tab)), "arquivos\n")
