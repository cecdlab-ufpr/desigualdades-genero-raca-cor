# Etapa 2 · ordem de execução (reprodução do zero)

Foco: gênero e raça/cor. Desfechos: FEM (mulheres ÷ total) e PPI (pretos+pardos+indígenas ÷ declarados).
Pré-requisitos: PostgreSQL com o banco `inep` e as etapas 00 a 03 já executadas (ver `METODOLOGIA.md`);
R 4.5 com `DBI`, `RPostgres`, `dplyr`, `tidyr`, `purrr`, `readr`, `ggplot2`, `segmented`, `trend`, `glmmTMB`, `DHARMa`,
`emmeans`, `broom.mixed`, `performance`, `sf`, `spdep`, `geobr`, `jsonlite`. Senha do banco: `%APPDATA%\postgresql\pgpass.conf`
(ou variável `PGPASSWORD`, ou o RStudio pergunta).

| Passo | Arquivo | Onde roda | O que faz |
|---|---|---|---|
| 1 | `sql/04a_censo2022_populacao.sql` | DBeaver | Tabela `etapa2.censo2022_cor_mun` (Censo 2022, SIDRA 9605; origem: `dados/censo2022_cor_raca_municipios_pr.csv`) |
| 2 | `sql/04b_etapa2_paineis.sql` | DBeaver | `etapa2.painel_curso` (curso × ano), `validacao_painel`, `serie_*`, `painel_mun_ano` |
| 2b | `sql/04c_censo2022_sexo.sql` | DBeaver | `etapa2.censo2022_sexo_mun` (Censo 2022, SIDRA 9514; gerado por `R/etapa2_00_gera_sql_censo_sexo.R` a partir de `dados/censo2022_sexo_municipios_pr.csv`) |
| 3 | `R/etapa2_01_descritiva_tendencia.R` | RStudio | Taxas por 1.000, Joinpoint (APC/AAPC), Mann-Kendall/Sen, ITS agregada. Figuras `fig_01`–`fig_03` |
| 4 | `R/etapa2_02_glmm.R` | RStudio | GLMM por desfecho (6). Lento: veja abaixo. Figuras `fig_04` |
| 5 | `R/etapa2_03_desigualdade_espacial.R` | RStudio | Theil, Gini, CV, razão de representação, Moran e LISA. Figuras `fig_05`, `fig_06` |
| 6 | `R/etapa2_05_diagnostico_residuos.R` | RStudio | Diagnóstico dos resíduos dos 6 modelos finais, em português (`fig_04_diag_qq`, `fig_04_diag_residuos`). Em paralelo: `DESFECHOS=<id>` e depois `MERGE=1` |
| 6b | `R/etapa2_04_numeros_apresentacao.R` | RStudio | JSON com os números dos slides |
| 7 | `APRESENTAÇÕES/build_deck_etapa2.js` | Node | Monta o `.pptx` (`npm install pptxgenjs`; `node build_deck_etapa2.js`) |

Funções comuns: `R/etapa2_funcoes.R`. Todos os resultados vão para `saidas/etapa2/*.csv` e para o banco como `etapa2.res_*`.

## GLMM (passo 4)

- Sequencial, tudo de uma vez: `source("R/etapa2_02_glmm.R")` (≈ 1 a 2 horas).
- Em paralelo (PowerShell/Git Bash), um processo por desfecho e depois a junção:
  `DESFECHOS=ppi_mat Rscript R/etapa2_02_glmm.R` (ids: `fem_ing fem_mat fem_conc ppi_ing ppi_mat ppi_conc`)
  e, no fim, `MERGE=1 Rscript R/etapa2_02_glmm.R`.
- `AR1=1` liga o AR(1) por curso (robustez, muito lento).

## Decisões metodológicas registradas

- PPI usa o total de **declarados** como denominador (a categoria "sem declaração" caiu de 62% para 22%).
  A proporção de sem declaração entra como covariável de sensibilidade.
- Feminino é modelado com **binomial** (proporção alta; o Poisson fica subdisperso); PPI com **Poisson → binomial negativa**.
  Efeitos: OR (gênero) e IRR (PPI) não são diretamente comparáveis. ZINB dispensado (ganho mínimo de AIC).
- "Programas básicos" (ABI) ficam fora dos modelos (só existem em 2022).
- Razão de representação: população do Censo 2022 em todos os anos, por local de oferta (não de residência). PPI: entre declarados (SIDRA 9605); feminino: % de mulheres da população (SIDRA 9514, 51,27% no PR).
- Gênero e desigualdade: o Theil/Gini de mulheres contra o total é ≈ 0 por construção (≈ 55% de mulheres em quase todo município); por isso gênero é descrito pela distribuição municipal da % de mulheres (`fig_05_fem_municipios`) e pela razão de representação.
- Joinpoint: no máximo 1 ponto, ≥ 3 anos por segmento, adotado só se Davies e teste F (quasi-Poisson) < 0,05.

## Apresentação final e relatório em LaTeX

| Passo | Arquivo | O que faz |
|---|---|---|
| 8 | `R/final_01_mapa_apresentacao.R` | Mapa simplificado do Paraná (ingressantes por município, 2022) usado na apresentação; requer `rmapshaper` |
| 9 | `APRESENTAÇÕES/build_deck_final.js` | Monta a apresentação final (`Genero_e_Raca_Cor_Ensino_Superior_Parana_2012-2022.pptx`); depois converta para PDF com o LibreOffice |
| 10 | `R/final_02_tabelas_latex.R` | Gera as 32 tabelas do relatório em `relatorio/tabelas/` (lê o banco e `saidas/etapa2`) |
| 11 | `R/final_03_copia_figuras_relatorio.R` | Copia as figuras (nomes sem acento) e o script da apresentação para `relatorio/` |
| 12 | `relatorio/main.tex` | Relatório ABNT (classe `abntex2`): `pdflatex main`, `bibtex main`, `pdflatex main` (duas vezes) |

