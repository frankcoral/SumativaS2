/*==============================================================================
  ASIGNATURA : Programación de Bases de Datos (PRY2206)
    Exp 1 – Semana 2 (Sumativa)

  ESTUDIANTE : Frank Cordoba
==============================================================================*/

SET SERVEROUTPUT ON;

/*------------------------------------------------------------------------------
  1) VARIABLES BIND (se declaran y se usan)
  - b_fecha_proceso_txt: fecha de proceso DD/MM/YYYY
  - b_id_ini / b_id_fin: rango de IDs a procesar (permite pruebas)
------------------------------------------------------------------------------*/
VARIABLE b_fecha_proceso_txt VARCHAR2(10)
VARIABLE b_id_ini NUMBER
VARIABLE b_id_fin NUMBER

/*------------------------------------------------------------------------------
  2) ASIGNACIÓN DE BIND (PRUEBA INICIAL)
------------------------------------------------------------------------------*/
EXEC :b_fecha_proceso_txt := '01/12/2020'
EXEC :b_id_ini := 100
EXEC :b_id_fin := 320

PRINT b_fecha_proceso_txt
PRINT b_id_ini
PRINT b_id_fin

/*------------------------------------------------------------------------------
  3) Limpiar tabla de salida antes de generar (requisito)
------------------------------------------------------------------------------*/
TRUNCATE TABLE USUARIO_CLAVE;

DECLARE
  /*----------------------------------------------------------------------------
    Conversión de fecha proceso desde BIND a DATE
  ----------------------------------------------------------------------------*/
  v_fecha_proceso DATE := TO_DATE(:b_fecha_proceso_txt,'DD/MM/YYYY');

  /*----------------------------------------------------------------------------
    Variables %TYPE (mínimo 3, aquí hay varias)
  ----------------------------------------------------------------------------*/
  v_id_emp        EMPLEADO.id_emp%TYPE;
  v_numrun_emp    EMPLEADO.numrun_emp%TYPE;
  v_dvrun_emp     EMPLEADO.dvrun_emp%TYPE;

  v_appaterno     EMPLEADO.appaterno_emp%TYPE;
  v_apmaterno     EMPLEADO.apmaterno_emp%TYPE;
  v_pnombre       EMPLEADO.pnombre_emp%TYPE;
  v_snombre       EMPLEADO.snombre_emp%TYPE;

  v_fecha_nac     EMPLEADO.fecha_nac%TYPE;
  v_fecha_cont    EMPLEADO.fecha_contrato%TYPE;
  v_sueldo_base   EMPLEADO.sueldo_base%TYPE;

  v_nombre_ec     ESTADO_CIVIL.nombre_estado_civil%TYPE;

  v_nombre_empleado USUARIO_CLAVE.nombre_empleado%TYPE;
  v_nombre_usuario  USUARIO_CLAVE.nombre_usuario%TYPE;
  v_clave_usuario   USUARIO_CLAVE.clave_usuario%TYPE;

  /*----------------------------------------------------------------------------
    Control para COMMIT/ROLLBACK
  ----------------------------------------------------------------------------*/
  v_total_emp   NUMBER := 0;
  v_procesados  NUMBER := 0;

  /*----------------------------------------------------------------------------
    Auxiliares para NOMBRE_USUARIO
  ----------------------------------------------------------------------------*/
  v_letra_ec       VARCHAR2(1);
  v_3letras_nombre VARCHAR2(3);
  v_largo_nombre   NUMBER;
  v_ult_dig_sueldo NUMBER;
  v_annos_trab     NUMBER;

  /*----------------------------------------------------------------------------
    Auxiliares para CLAVE_USUARIO
  ----------------------------------------------------------------------------*/
  v_run_str        VARCHAR2(20);
  v_tercer_dig_run VARCHAR2(1);
  v_anno_nac_mas2  VARCHAR2(4);

  v_ult3_m1        NUMBER;
  v_ult3_fmt       VARCHAR2(3);

  v_ap_low         VARCHAR2(60);
  v_2letras_ap     VARCHAR2(2);

  v_mmYYYY         VARCHAR2(6);

BEGIN
  /* Dejar trazabilidad en DBMS_OUTPUT */
  DBMS_OUTPUT.PUT_LINE('Binds: fecha='||:b_fecha_proceso_txt||
                       ', id_ini='||:b_id_ini||', id_fin='||:b_id_fin);

  /*--------------------------------------------------------------------------
    Total empleados del rango: se usa para validar que procesamos todo.
  --------------------------------------------------------------------------*/
  SELECT COUNT(*)
    INTO v_total_emp
    FROM EMPLEADO
   WHERE id_emp BETWEEN :b_id_ini AND :b_id_fin;

  DBMS_OUTPUT.PUT_LINE('Rango IDs: '||:b_id_ini||' a '||:b_id_fin);
  DBMS_OUTPUT.PUT_LINE('Total empleados en rango: '||v_total_emp);
  DBMS_OUTPUT.PUT_LINE('Fecha proceso (bind): '||TO_CHAR(v_fecha_proceso,'DD/MM/YYYY'));

  /*--------------------------------------------------------------------------
    Procesamiento: recuperar datos con SQL, construir usuario/clave en PL/SQL
  --------------------------------------------------------------------------*/
  FOR r IN (
    SELECT e.id_emp, e.numrun_emp, e.dvrun_emp,
           e.appaterno_emp, e.apmaterno_emp, e.pnombre_emp, e.snombre_emp,
           e.fecha_nac, e.fecha_contrato, e.sueldo_base,
           ec.nombre_estado_civil
      FROM EMPLEADO e
      JOIN ESTADO_CIVIL ec ON ec.id_estado_civil = e.id_estado_civil
     WHERE e.id_emp BETWEEN :b_id_ini AND :b_id_fin
     ORDER BY e.id_emp
  ) LOOP
    /* 1) Pasar datos a variables (PL/SQL) */
    v_id_emp      := r.id_emp;
    v_numrun_emp  := r.numrun_emp;
    v_dvrun_emp   := r.dvrun_emp;

    v_appaterno   := r.appaterno_emp;
    v_apmaterno   := r.apmaterno_emp;
    v_pnombre     := r.pnombre_emp;
    v_snombre     := r.snombre_emp;

    v_fecha_nac   := r.fecha_nac;
    v_fecha_cont  := r.fecha_contrato;
    v_sueldo_base := r.sueldo_base;

    v_nombre_ec   := r.nombre_estado_civil;

    /* 2) NOMBRE_EMPLEADO: PNOMBRE [SNOMBRE] APPATERNO APMATERNO */
    IF v_snombre IS NULL THEN
      v_nombre_empleado := TRIM(v_pnombre||' '||v_appaterno||' '||v_apmaterno);
    ELSE
      v_nombre_empleado := TRIM(v_pnombre||' '||v_snombre||' '||v_appaterno||' '||v_apmaterno);
    END IF;

    /*======================================================================
      3) NOMBRE_USUARIO
    ======================================================================*/
    v_letra_ec       := SUBSTR(LOWER(v_nombre_ec), 1, 1);
    v_3letras_nombre := UPPER(SUBSTR(v_pnombre, 1, 3));
    v_largo_nombre   := LENGTH(v_pnombre);
    v_ult_dig_sueldo := MOD(v_sueldo_base, 10);

    v_annos_trab := GREATEST(0, TRUNC(MONTHS_BETWEEN(v_fecha_proceso, v_fecha_cont)/12));

    v_nombre_usuario :=
        v_letra_ec
      || v_3letras_nombre
      || TO_CHAR(v_largo_nombre)
      || '*'
      || TO_CHAR(v_ult_dig_sueldo)
      || v_dvrun_emp
      || TO_CHAR(v_annos_trab)
      || CASE WHEN v_annos_trab < 10 THEN 'X' ELSE '' END;

    /*======================================================================
      4) CLAVE_USUARIO
    ======================================================================*/
    v_run_str := TO_CHAR(v_numrun_emp);
    IF LENGTH(v_run_str) < 3 THEN
      v_run_str := LPAD(v_run_str, 3, '0');
    END IF;
    v_tercer_dig_run := SUBSTR(v_run_str, 3, 1);

    v_anno_nac_mas2 := TO_CHAR(EXTRACT(YEAR FROM v_fecha_nac) + 2);

    v_ult3_m1 := MOD(v_sueldo_base, 1000) - 1;
    IF v_ult3_m1 < 0 THEN
      v_ult3_m1 := 999;
    END IF;
    v_ult3_fmt := LPAD(TO_CHAR(v_ult3_m1), 3, '0');

    v_ap_low := LOWER(v_appaterno);

    IF UPPER(v_nombre_ec) = 'CASADO'
       OR UPPER(v_nombre_ec) LIKE 'ACUERDO%' THEN
      v_2letras_ap := SUBSTR(v_ap_low, 1, 2);
    ELSIF UPPER(v_nombre_ec) IN ('DIVORCIADO','SOLTERO') THEN
      v_2letras_ap := SUBSTR(v_ap_low, 1, 1) || SUBSTR(v_ap_low, -1, 1);
    ELSIF UPPER(v_nombre_ec) = 'VIUDO' THEN
      v_2letras_ap := SUBSTR(v_ap_low, -3, 1) || SUBSTR(v_ap_low, -2, 1);
    ELSIF UPPER(v_nombre_ec) = 'SEPARADO' THEN
      v_2letras_ap := SUBSTR(v_ap_low, -2, 2);
    ELSE
      v_2letras_ap := SUBSTR(v_ap_low, 1, 2);
    END IF;

    v_mmYYYY := TO_CHAR(v_fecha_proceso, 'MMYYYY');

    v_clave_usuario :=
        v_tercer_dig_run
      || v_anno_nac_mas2
      || v_ult3_fmt
      || v_2letras_ap
      || TO_CHAR(v_id_emp)
      || v_mmYYYY;

    /* 5) Insertar resultado */
    INSERT INTO USUARIO_CLAVE
      (id_emp, numrun_emp, dvrun_emp, nombre_empleado, nombre_usuario, clave_usuario)
    VALUES
      (v_id_emp, v_numrun_emp, v_dvrun_emp, v_nombre_empleado, v_nombre_usuario, v_clave_usuario);

    v_procesados := v_procesados + 1;
  END LOOP;

  /*--------------------------------------------------------------------------
    6) COMMIT / ROLLBACK
  --------------------------------------------------------------------------*/
  IF v_procesados = v_total_emp THEN
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK -> Procesados '||v_procesados||'/'||v_total_emp||' (COMMIT)');
  ELSE
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('ERROR -> Procesados '||v_procesados||'/'||v_total_emp||' (ROLLBACK)');
  END IF;

EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('ERROR GENERAL -> ROLLBACK: '||SQLERRM);
END;
/

--------------------------------------------------------------------------------
-- 7) PRUEBAS
--------------------------------------------------------------------------------

-- Prueba A: conteos deben coincidir
SELECT (SELECT COUNT(*) FROM EMPLEADO WHERE id_emp BETWEEN :b_id_ini AND :b_id_fin) AS total_empleado_rango,
       (SELECT COUNT(*) FROM USUARIO_CLAVE) AS total_usuario_clave
FROM dual;

-- Prueba B: mostrar resultados (captura) ordenados por ID
SELECT *
  FROM USUARIO_CLAVE
 ORDER BY id_emp;

-- Prueba C: mostrar solo primeras filas (captura rápida)
SELECT *
  FROM USUARIO_CLAVE
 WHERE id_emp IN (100,110,120,130,140,150)
 ORDER BY id_emp;
