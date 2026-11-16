-- =====================================================================
-- 00b - Ajustes da base conforme o dicionário de dados do INEP
-- (dicionário_dados_educação_superior.xlsx, aba cadastro_cursos)
-- Rodar logo após 00_importacao_duckdb.sql, no banco "inep".
-- Pode ser reexecutado: cada passo verifica se ainda é necessário.
-- =====================================================================

-- 1. Códigos CINE: o dicionário define como texto (Char 2/3/4) com zeros
--    à esquerda ("01", "041", "0413"); a planilha os gravou como número.
ALTER TABLE public.censo_pr_2012_2022
    ALTER COLUMN co_cine_area_geral      TYPE varchar(2) USING lpad(co_cine_area_geral::text, 2, '0'),
    ALTER COLUMN co_cine_area_especifica TYPE varchar(3) USING lpad(co_cine_area_especifica::text, 3, '0'),
    ALTER COLUMN co_cine_area_detalhada  TYPE varchar(4) USING lpad(co_cine_area_detalhada::text, 4, '0');

-- 2. CO_CINE_ROTULO (Char 7): a planilha traz o código entre aspas ("0413A01")
--    e, em 2020, o código veio numa coluna à parte (CO_CINE_ROTULO2, que não
--    existe no dicionário). Unifica numa só coluna, sem aspas.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.columns
             WHERE table_name = 'censo_pr_2012_2022' AND column_name = 'co_cine_rotulo2') THEN
    UPDATE public.censo_pr_2012_2022 SET co_cine_rotulo = coalesce(co_cine_rotulo, co_cine_rotulo2);
    ALTER TABLE public.censo_pr_2012_2022 DROP COLUMN co_cine_rotulo2;
  END IF;
END $$;
UPDATE public.censo_pr_2012_2022 SET co_cine_rotulo = replace(co_cine_rotulo, '"', '')
WHERE co_cine_rotulo LIKE '%"%';
ALTER TABLE public.censo_pr_2012_2022 ALTER COLUMN co_cine_rotulo TYPE varchar(7);

-- 3. TP_REDE (1 Pública / 2 Privada) veio vazia em todo o ano de 2013.
--    Reconstruída a partir de TP_CATEGORIA_ADMINISTRATIVA, com a mesma
--    correspondência observada nos demais anos: 1,2,3,7 -> Pública; 4,5 -> Privada.
UPDATE public.censo_pr_2012_2022
SET tp_rede = CASE WHEN tp_categoria_administrativa IN (1, 2, 3, 7) THEN 1
                   WHEN tp_categoria_administrativa IN (4, 5, 6, 8, 9) THEN 2 END
WHERE tp_rede IS NULL;

-- 4. TP_GRAU_ACADEMICO: o dicionário só prevê 1 a 4 ou nulo (não aplicável a
--    sequenciais e a cursos de Área Básica de Ingresso - ABI). Em 2022 os cursos
--    ABI vieram com 0; padronizado para nulo como nos demais anos.
UPDATE public.censo_pr_2012_2022 SET tp_grau_academico = NULL WHERE tp_grau_academico = 0;

-- 5. Colunas que não constam no dicionário e estão 100% vazias em todos os anos
ALTER TABLE public.censo_pr_2012_2022
    DROP COLUMN IF EXISTS in_comunitaria,   DROP COLUMN IF EXISTS in_confessional,
    DROP COLUMN IF EXISTS qt_ing_rvppi,     DROP COLUMN IF EXISTS qt_ing_rvquilo,
    DROP COLUMN IF EXISTS qt_ing_rvrefu,    DROP COLUMN IF EXISTS qt_ing_rvpovt,
    DROP COLUMN IF EXISTS qt_ing_rvidoso,   DROP COLUMN IF EXISTS qt_ing_rvintern,
    DROP COLUMN IF EXISTS qt_ing_rvmedal,   DROP COLUMN IF EXISTS qt_ing_rvtrans,
    DROP COLUMN IF EXISTS qt_mat_rvppi,     DROP COLUMN IF EXISTS qt_mat_rvquilo,
    DROP COLUMN IF EXISTS qt_mat_rvrefu,    DROP COLUMN IF EXISTS qt_mat_rvpovt,
    DROP COLUMN IF EXISTS qt_mat_rvidoso,   DROP COLUMN IF EXISTS qt_mat_rvintern,
    DROP COLUMN IF EXISTS qt_mat_rvmedal,   DROP COLUMN IF EXISTS qt_mat_rvtrans,
    DROP COLUMN IF EXISTS qt_conc_rvppi,    DROP COLUMN IF EXISTS qt_conc_rvquilo,
    DROP COLUMN IF EXISTS qt_conc_rvrefu,   DROP COLUMN IF EXISTS qt_conc_rvpovt,
    DROP COLUMN IF EXISTS qt_conc_rvidoso,  DROP COLUMN IF EXISTS qt_conc_rvintern,
    DROP COLUMN IF EXISTS qt_conc_rvmedal,  DROP COLUMN IF EXISTS qt_conc_rvtrans;

-- 6. Colunas PER_* não constam no dicionário: são derivadas, calculadas por
--    curso como 100 * QT_ING_x / QT_ING (verificado), valendo 0 quando QT_ING = 0.
--    Mantidas, mas NÃO devem ser usadas para médias (média de % entre cursos
--    não é o % do total). As análises usam as contagens QT_*.
COMMENT ON COLUMN public.censo_pr_2012_2022.per_qt_ing_preta            IS 'Derivada (fora do dicionário INEP): 100*qt_ing_preta/qt_ing; 0 quando qt_ing=0';
COMMENT ON COLUMN public.censo_pr_2012_2022.per_qt_ing_parda            IS 'Derivada (fora do dicionário INEP): 100*qt_ing_parda/qt_ing; 0 quando qt_ing=0';
COMMENT ON COLUMN public.censo_pr_2012_2022.per_qt_ing_preta_parda      IS 'Derivada (fora do dicionário INEP): 100*(qt_ing_preta+qt_ing_parda)/qt_ing; 0 quando qt_ing=0';
COMMENT ON COLUMN public.censo_pr_2012_2022.per_qt_ing_vg_prog_especial IS 'Derivada (fora do dicionário INEP): 100*qt_ing_vg_prog_especial/qt_ing; nula em 2012-2013 (variável não coletada)';

-- Conferência
SELECT count(*) AS linhas,
       (SELECT count(*) FROM information_schema.columns WHERE table_name = 'censo_pr_2012_2022') AS colunas,
       count(*) FILTER (WHERE tp_rede IS NULL)            AS rede_nula,
       count(*) FILTER (WHERE tp_grau_academico = 0)      AS grau_zero,
       count(*) FILTER (WHERE co_cine_rotulo IS NULL)     AS rotulo_nulo,
       min(length(co_cine_area_geral)) || '-' || max(length(co_cine_area_geral)) AS dig_area_geral,
       min(length(co_cine_rotulo))     || '-' || max(length(co_cine_rotulo))     AS dig_rotulo
FROM public.censo_pr_2012_2022;
