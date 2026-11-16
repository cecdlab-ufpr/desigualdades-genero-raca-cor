---
editor_options: 
  markdown: 
    wrap: 72
---

# Base espacial integrada – Censo da Educação Superior, Paraná (2012–2022)

Grupo: Gênero e raça/cor. Este documento descreve como reproduzir todo o
procedimento, da planilha original até a base espacial validada.

## 1. Insumos

| Arquivo | Origem |
|------------------------------------|------------------------------------|
| `INEP_Censo_PR_2012_2022.xlsx` | Censo da Educação Superior (INEP), cursos do PR, aba `INEP2012_2022` |
| `dicionário_dados_educação_superior.xlsx` | Dicionário de dados do INEP (abas `cadastro_cursos` e `cadastro_ies`); a base corresponde à aba `cadastro_cursos` (200 variáveis) |
| `dados/ibge_municipios_pr.csv` | API de Localidades do IBGE (`/localidades/estados/41/municipios`), consultada em 04/10/2026 |
| Malha municipal | IBGE, via pacote `geobr` (`read_municipality(code_muni = "PR", year = 2022)`) |

Software: PostgreSQL 18 (banco `inep`), DBeaver 26, DuckDB 1.5 (apenas
para a importação do .xlsx), R 4.5 com `DBI`, `RPostgres`, `geobr`,
`sf`, `dplyr`.

## 2. Passo a passo

1.  Criar o banco: `CREATE DATABASE inep;`
2.  `sql/00_importacao_duckdb.sql`: importa a planilha para
    `public.censo_pr_2012_2022`.
    -   Linhas: 38.323 na planilha; 11.355 estavam vazias (só fórmulas
        de percentual, sem ano) e foram descartadas → **26.968 linhas**
        (curso × ano), 231 colunas.
    -   Tipos: texto → `varchar`; percentuais (`PER_*`) → `double`;
        contagens e códigos → `bigint`.
    -   Nomes de coluna convertidos para minúsculas.
3.  `sql/00b_ajustes_dicionario.sql`: alinha a tabela ao dicionário do
    INEP (ver seção 3).
4.  `sql/00c_comentarios_dicionario.sql`: grava a descrição e as
    categorias de cada variável do dicionário como comentário da coluna
    (visível no DBeaver).
5.  `sql/01_item1_frequencias.sql`: tabelas do item 1 (schema `item1`).
6.  `sql/02a_ref_municipios_ibge.sql`: tabela de referência com os 399
    municípios do IBGE.
7.  `sql/02b_item2_base_municipal.sql`: checagens da chave e bases
    municipais (schema `item2`).
8.  `R/item2_base_espacial.R`: lê o banco, lê a malha, valida e faz a
    junção; grava em `saidas/`.
9.  `sql/03_relatorio_analises.sql`: análises do relatório parcial
    (schema `relatorio`): caracterização, qualidade, medidas-resumo,
    grupos (rede, área CINE, mesorregião), série temporal, concentração
    municipal.
10. `R/relatorio_figuras_espacial.R`: gráficos e mapas
    (`saidas/figuras/`), I de Moran e LISA (gravados em
    `relatorio.r13_*`).

Os scripts SQL podem ser executados no DBeaver (conexão
`inep (Censo PR)`, Alt+X) ou via `psql`. Todos recriam seus objetos,
podendo ser reexecutados.

## 3. Conferência com o dicionário de dados

Todas as 200 variáveis do dicionário (`cadastro_cursos`) estão na base.
As variáveis usadas nas análises (`QT_ING*`, `QT_CONC*` por sexo e
cor/raça, `CO_MUNICIPIO`) foram coletadas em **todos** os anos de 2012 a
2022 segundo o dicionário, e os domínios observados são compatíveis com
ele (`TP_DIMENSAO` = 1 e `TP_MODALIDADE_ENSINO` = 1 em todas as linhas;
`IN_CAPITAL` = 1 somente em Curitiba; região/UF = Sul/PR/41).

Inconsistências encontradas e tratamento
(`sql/00b_ajustes_dicionario.sql`):

| Variável | Dicionário | Encontrado na planilha | Tratamento |
|------------------|------------------|------------------|------------------|
| `CO_CINE_AREA_GERAL/ESPECIFICA/DETALHADA` | Texto, 2/3/4 caracteres | Número, sem zeros à esquerda (ex.: `4` em vez de `04`) | Convertidas para texto com zeros à esquerda |
| `CO_CINE_ROTULO` | Texto, 7 caracteres | Entre aspas (`"0413A01"`); em 2020 vazio e preenchido em `CO_CINE_ROTULO2` | Aspas removidas; 2020 unificado; `CO_CINE_ROTULO2` excluída |
| `TP_REDE` | 1 Pública / 2 Privada | Vazia em todo o ano de 2013 | Reconstruída por `TP_CATEGORIA_ADMINISTRATIVA` (1,2,3,7 → 1; 4,5 → 2), regra idêntica à dos demais anos |
| `TP_GRAU_ACADEMICO` | 1–4 ou nulo (não se aplica a sequenciais e ABI) | Valor `0` em 23 cursos ABI de 2022 | Padronizado para nulo |
| `IN_COMUNITARIA`, `IN_CONFESSIONAL`, `QT_*_RV{PPI,QUILO,REFU,POVT,IDOSO,INTERN,MEDAL,TRANS}` | Não constam | 100% vazias | Excluídas (24 colunas) |
| `PER_QT_ING_*` (4 colunas) | Não constam | Derivadas: `100 × QT_ING_x / QT_ING` por curso (0 quando `QT_ING` = 0) | Mantidas e documentadas; não usadas (média de % entre cursos não equivale ao % do total) |

Pontos que **não são erro**, mas afetam a interpretação: - `QT_CURSO` =
0 em 224 linhas: cursos de Área Básica de Ingresso (ABI). Não contam
como curso, mas seus alunos entram nas contagens; por isso `n_cursos`
(item 2) usa `sum(qt_curso)` e não o número de linhas. - `QT_ING` \>
`QT_MAT` em 1.547 linhas: pelo dicionário, matrícula = alunos "cursando
ou formados"; ingressantes que trancaram/desvincularam no mesmo ano não
são matrícula. - `QT_*_CORND` significa "não dispõe da informação **ou**
não declarada": parte da queda de \~61% (2012) para 8–22% (2022) reflete
melhoria do registro pelas IES. Rótulo usado nas tabelas: "Não
declarada/sem informação". - A categoria administrativa 7 (Especial)
aparece de 2012 a 2016, coerente com a nota do dicionário ("Em 2012, foi
criada a nova opção 7 Especial").

Após os ajustes a tabela tem 26.968 linhas e 204 colunas. Contagens de
alunos por sexo e cor/raça não foram alteradas pelos ajustes.

## 4. Item 2b – Chave territorial

`CO_MUNICIPIO` é, pelo dicionário, o "Código do IBGE do Município do
local de oferta do curso" (numérico, 7 dígitos), o que confirma a chave
de junção.

Chave: `co_municipio` (INEP) = `co_municipio_ibge` (API IBGE) =
`code_muni` (geobr), código IBGE de 7 dígitos. Resultado das checagens
(`item2.validacao_chave` e script R):

| Checagem | Resultado |
|------------------------------------|------------------------------------|
| Tipo da variável | INEP `bigint`; IBGE `integer`; geobr `numeric` → padronizado como inteiro no R |
| Nº de dígitos | 7 em todas as bases |
| Valores ausentes | 0 |
| Códigos fora do PR (não iniciam com 41) | 0 |
| Códigos duplicados (referência IBGE e malha) | 0 |
| Código INEP com mais de um nome | 0 |
| Duplicidade curso × ano na base INEP | 0 |
| Códigos INEP sem correspondência no IBGE | 0 |
| Nome divergente entre INEP e IBGE (sem acento/caixa) | 0 |
| Municípios com oferta de curso na base INEP | 84 (79 em 2012, 68 em 2022) |
| Municípios sem oferta | 315 → recebem 0 nas contagens e NULL nos percentuais |

## 5. Bases produzidas (schema `item2`)

-   `mun_ano`: agregado município × ano, só municípios com oferta.
-   `mun_painel`: 399 municípios × 11 anos = 4.389 linhas, com zeros
    onde não há oferta.
-   `mun_2012_2022`: 399 linhas; indicadores de 2012, 2022 e do período
    (base dos mapas).

Indicadores (para ingressantes `ing_` e concluintes `conc_`): -
`pct_fem`: % feminino; - `pct_ppi`: % pretos + pardos + indígenas sobre
o total; - `pct_ppi_decl`: % PPI só entre quem declarou raça/cor
(**preferível para comparar anos**, pois a não declaração caiu de \~61%
em 2012 para \~8–22% em 2022); - `pct_cor_nd`: % sem
declaração/informação de raça/cor. - `n_cursos` = soma de `QT_CURSO`
(cursos ABI não contam); `n_ies` = IES distintas.

## 6. Item 2c – Validação da junção

No R, a malha (399 polígonos) é a base da esquerda (`left_join`). O
script interrompe com erro se alguma condição falhar:

-   399 linhas e 399 códigos distintos após a junção;
-   nenhum polígono sem registro correspondente;
-   nenhum código presente só em uma das bases.

Resultado: **399 municípios preservados, sem perdas nem duplicações**.
Os totais de ingressantes e concluintes do painel são iguais aos da base
original (diferença 0).

## 7. Saídas (`saidas/`)

| Arquivo | Uso |
|------------------------------------|------------------------------------|
| `base_espacial_pr.gpkg` | Base espacial completa, nomes de coluna originais (R, QGIS, GeoDa) |
| `base_espacial_pr.shp` (+ .dbf/.shx/.prj/.cpg) | Para o GeoDa; nomes curtos (limite de 10 caracteres) |
| `dicionario_shp.csv` | Correspondência nome curto (shp) → nome original |

Sistema de referência: SIRGAS 2000 (EPSG:4674), geometrias válidas,
nenhuma vazia.

## 8. Limitações

-   A base é agregada por curso: não contém o cruzamento observado
    gênero × raça/cor. As tabelas `t15`, `t16` e `t18` do item 1 são
    **estimativas** (independência entre gênero e raça/cor dentro de
    cada curso).
-   Todos os cursos da base são presenciais (`tp_modalidade_ensino = 1`,
    `tp_dimensao = 1`). Pelo dicionário, cursos a distância não têm
    município calculado; portanto a base espacial representa apenas a
    oferta presencial.
-   A categoria "Não declarada/sem informação" de cor/raça mistura
    recusa do aluno e ausência de registro pela IES, e seu peso varia
    muito entre os anos.
