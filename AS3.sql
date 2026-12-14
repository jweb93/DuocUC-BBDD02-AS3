-- ================================================================
-- PRY2205 - Consulta de Bases de Datos - Semana 8
-- Actividad sumativa: Aplicando control de acceso a bases de datos
-- ================================================================
   
-- ================================================================
-- ENTORNO DE EJECUCIÓN
-- ================================================================
-- Motor: Oracle AI Database 26ai Free
-- Versión: 23.26.3.0.0
-- Modalidad: instalación local mediante Docker
-- Usuario administrador: SYSTEM
-- Nombre del servicio: FREEPDB1
-- Herramienta de desarrollo: Oracle SQL Developer
-- ================================================================
   
-- ============================================================
-- USUARIO SYSTEM
-- CASO 1: Estrategia de seguridad
-- ============================================================

-- Crear usuario PRY2205_USER1
CREATE USER PRY2205_USER1 
IDENTIFIED BY "CIq1EwSj6OpUlP" 
DEFAULT TABLESPACE USERS
TEMPORARY TABLESPACE TEMP
QUOTA UNLIMITED ON USERS;   -- No limitamos la cuota ya que este usuario creará y poblará el modelo de datos

-- Crear usuario PRY2205_USER2
CREATE USER PRY2205_USER2 
IDENTIFIED BY "B5y1YyH6RW6gAy" 
DEFAULT TABLESPACE USERS
TEMPORARY TABLESPACE TEMP
QUOTA 1M ON USERS;         -- Limitamos la cuota ya que este usuario no almacenará tablas ni índices.

-- Creación de roles
create role PRY2205_ROL_D;
create role PRY2205_ROL_P;

-- Asignación de roles
grant PRY2205_ROL_D to PRY2205_USER1;
grant PRY2205_ROL_P to PRY2205_USER2;

-- Asignación de privilegios para crear sesión:
grant create session to PRY2205_USER1;
grant create session to PRY2205_USER2;

-- Privilegios de sistema del rol PRY2205_ROL_D del usuario PRY2205_USER1:
grant create table to PRY2205_ROL_D;            -- esto nos permitirá crear las tablas del modelo. Luego, al ser creador de tablas, el usuario podrá
                                                -- consultarlas, modificarlas, poblarlas, eliminarlas y crear índices
grant create view to PRY2205_ROL_D;             -- esto nos permitirá abordar el caso 3
grant create synonym to PRY2205_ROL_D;          -- para crear sinónimos privados (se optó por uno en la vista del caso 3)
grant create public synonym to PRY2205_ROL_D;   -- para crear sinónimos publicos



-- Privilegios de sistema del rol PRY2205_ROL_P del usuario PRY2205_USER2:
grant create sequence to PRY2205_ROL_P;         -- para crear la secuencia del Caso 2
grant create procedure to PRY2205_ROL_P;        -- se incluye porque el enunciado lo explicita, pero no fue necesario crear procedimientos
grant create role to PRY2205_ROL_P;             -- se incluye porque el enunciado lo explicita, pero no fue necesario crear roles con usuario PRY2205_USER2

-- Luego de creado y poblado el modelo se le asignarán privilegios de lectura a este rol.

-- Crear conexión PRY2205_CONEXION_USER1 para usuario PRY2205_USER1
-- En el modal de creación de conexión, no se selecciona el radiobutton que dice 'SID' con valor 'xe',
-- sino que se debe escoger 'Nombre del Servicio' y completar 'FREEPDB1'

-- Crear conexión PRY2205_CONEXION_USER2 para PRY2205_USER2

-- ============================================================
-- USUARIO PRY2205_USER1
-- montar el modelo y poblarlo
-- crear sinónimos
-- ============================================================
-- Configuración de fecha
alter session set NLS_DATE_FORMAT = 'DD-MM-YYYY';
-- Ejecución script de poblamiento: PRY2205_Exp3_S8_CreaEsquemaPoblado (forma B) 1.sql
-- Dicha ejecución creará las tablas en el esquema PRY2205_USER1


-- Estrategia para usar nombres alternativos de los objetos
-- Sinónimos públicos para uso del PRY2205_USER2 en el caso 2. Las tablas se especifican con el esquema PRY2205_USER1
CREATE OR REPLACE PUBLIC SYNONYM syn_valor_multa_prestamo
FOR PRY2205_USER1.valor_multa_prestamo;

CREATE OR REPLACE PUBLIC SYNONYM syn_prestamo
FOR PRY2205_USER1.prestamo;

CREATE OR REPLACE PUBLIC SYNONYM syn_alumno
FOR PRY2205_USER1.alumno;

CREATE OR REPLACE PUBLIC SYNONYM syn_carrera
FOR PRY2205_USER1.carrera;

CREATE OR REPLACE PUBLIC SYNONYM syn_rebaja_multa
FOR PRY2205_USER1.rebaja_multa;

CREATE OR REPLACE PUBLIC SYNONYM syn_libro
FOR PRY2205_USER1.libro;

CREATE OR REPLACE PUBLIC SYNONYM syn_detalle_prestamo_mensual
FOR PRY2205_USER1.detalle_prestamo_mensual;

-- Ahora si finalizamos los privilegios del rol PRY2205_ROL_P del usuario PRY2205_USER2
grant select on syn_valor_multa_prestamo to PRY2205_ROL_P;
grant select on syn_prestamo             to PRY2205_ROL_P;
grant select on syn_libro                to PRY2205_ROL_P;
grant select on syn_alumno               to PRY2205_ROL_P;
grant select on syn_carrera              to PRY2205_ROL_P;
grant select on syn_rebaja_multa         to PRY2205_ROL_P;

grant select, insert on syn_detalle_prestamo_mensual to PRY2205_ROL_P;



-- ============================================================
-- USUARIO PRY2205_USER2
-- CASO 2: Creación de Informe
-- CONSIDERACIONES:
--   1. La actividad dice "si el día de ejecución del proceso es el 31 de mayo de 2021, se analizarán los préstamos iniciados en mayo del año 2020"
--      -> Se asume entonces que no se necesitan los prestamos ocurridos desde ese mes a la fecha, sino que solo los de ese mes puntual.

--   2. La imagen ejemplo en la actividad aclara que prestamos con 6 días de atraso tienen multa 0.
--      También aclara que el primer intervalo incluye ambos límites [1, 3], mientras que el segundo solo incluye el limite superior (3, 5].
--      Los siguientes intervalos no se solapan asi que se considerará que todos los demás incluyen ambos límites.
--      El problema de esto es que no nos permite realizar un NONEQUIJOIN, ya que obtendríamos 2 valores posibles de multa para prestamos con 3 días de atraso
--      Lo más facil para resolver esto sería corregir el valor del intervalo 2 para que CANT_DIAS_INI sea 4 y no 3, sin embargo, asumimos que cambiar los datos
--      no es una opción válida. 
--      -> Se optó por encerrar toda la consulta de prestamos en una subquery para aprovechar el cálculo de días y usarlo en otra subquery que obtiene la multa
--          más pequeña y de ese modo contar solo 1 vez el caso.

--   3. También se puede notar que los días de atraso siempre son enteros, asi que se redondeará la diferencia en fecha y hora, ya que así se especifica 
--      en la hoja 2 de la Actividad sobre los calculos numéricos. Esto además es consistente con el prestamo 59029 que el atraso es mayor a 0 pero menor a 24 hrs
--      y aun asi se cuenta 1 día en la imagen de ejemplo.

--   4. Es posible que un libro no tenga registro de FECHA_ENTREGA. Esto podría pasar porque efectivamente un libro no se devolvió,
--      o bien porque se devolvió pero por algún motivo no se registró la devolución. 
--      -> Ante este escenario, se optará por considerar 0 días de atraso,
--          ya que así el calculo de multa será 0, lo cual sería cierto si efectivamente el libro no fue devuelto (> 99 días). Sería ideal imputar null para
--          mantener la interpretación de que no se sabe si no fue devuelto, o bien la fecha no fue registrada, pero la definición de la tabla fijó la 
--          restricción dias_atraso_devolucion NUMBER(5) NOT NULL.
-- ============================================================


-- Creación de la secuencia para generar correlativo
create sequence SEQ_DET_PRESTAMO_MENSUAL
increment by 1
start with 1
minvalue 1
maxvalue 999999  -- ya que la tabla destino define: correlativo NUMBER(6)
nocache
nocycle;

-- Reinicio de la secuencia en caso de ser necesario poblar la tabla DETALLE_PRESTAMO_MENSUAL desde 0.
-- alter sequence SEQ_DET_PRESTAMO_MENSUAL restart start with 1;

-- Limpieza de la tabla DETALLE_PRESTAMO_MENSUAL en caso de ser necesario poblarla desde 0. Lo debe hacer el PRY2205_USER1
-- delete from syn_detalle_prestamo_mensual;


-- Registro del reporte de multas
insert into syn_detalle_prestamo_mensual
       (correlativo, fecha_proceso, prestamoid, libro, ejemplarid, alumno, carrera, dias_atraso_devolucion, valor_multa)

select
    SEQ_DET_PRESTAMO_MENSUAL.NEXTVAL as CORRELATIVO,
    datos.FECHA_PROCESO,
    datos.PRESTAMOID,
    datos.LIBRO,
    datos.EJEMPLARID,
    datos.ALUMNO,
    datos.CARRERA,
    datos.DIAS_ATRASO,
    nvl(
        round(
                (select min(vmp.valor_multa) -- Esto asegura que solo se obtenga 1 valor de multa cuando hay 3 días de atraso
                from syn_valor_multa_prestamo vmp
                where datos.dias_atraso between vmp.cant_dias_ini and vmp.cant_dias_ter
                ) * (1 - datos.REBAJA_MULTA)
            ),
        0
    ) as VALOR_MULTA

from
    (select
        to_char(SYSDATE, 'MM/YYYY') as FECHA_PROCESO,
        p.prestamoid as PRESTAMOID,
        l.nombre_libro as LIBRO,
        p.ejemplarid as EJEMPLARID,
        a.nombre || ' ' || a.apaterno || ' ' || a.amaterno as ALUMNO,
        c.descripcion as CARRERA,
        nvl(rm.porc_rebaja_multa / 100, 0) as REBAJA_MULTA,
        case
            when p.fecha_entrega is null or p.hora_entrega is null then 0
            else
                greatest(
                    0,
                    round(
                        to_date(
                            to_char(p.fecha_entrega, 'DD-MM-YYYY')
                            || ' ' || p.hora_entrega,
                            'DD-MM-YYYY HH24:MI'
                        )
                        -
                        to_date(
                            to_char(p.fecha_termino, 'DD-MM-YYYY')
                            || ' ' || p.hora_termino,
                            'DD-MM-YYYY HH24:MI'
                        )
                    )
                )
        end as DIAS_ATRASO
    from 
        syn_prestamo p
        left join syn_libro l on p.libroid = l.libroid
        left join syn_alumno a on p.alumnoid = a.alumnoid
        left join syn_carrera c on a.carreraid = c.carreraid
        left join syn_rebaja_multa rm on c.carreraid = rm.carreraid
    where
        p.fecha_inicio >= add_months(trunc(SYSDATE, 'MM'), -12)
        and
        p.fecha_inicio < add_months(trunc(SYSDATE, 'MM'), -11) 

    ) datos
;

commit;

-- Verificación
select * from syn_detalle_prestamo_mensual order by correlativo asc;



-- ============================================================
-- USUARIO PRY2205_USER1
-- CASO 3: Optimización de sentencias SQL
-- CONSIDERACIONES:
--      0. Considero que el enunciado de los campos a incluir es poco específico en muchas ocasiones. Por eso me veo en la obligación de reportar aquí todas
--         esas ambigüedades y generar supuestos.

--      1. -> Se asume que el número correlativo es nuevo y distinto al correlativo de la tabla DETALLE_PRESTAMO_MENSUAL

--      2. Existe una agrupación por carrera, pero como además solicitan el campo FECHA_PROCESO, entonces no debería agrupar registros de igual carrera,
--         pero diferente proceso.

--      3. El enunciado solicita "y por carrera mostrar el total de alumnos, cantidad de alumnos que solicitaron libros,
--         total de alumnos que devolvieron los libros dentro y fuera del plazo, el valor total de multas". No me queda claro si esos 5 campos, son todos
--         dentro de la agrupación por carrera, o solo el primero. Asumiré que todos van agrupados.

--         Como se trata de una agrupación, no necesariamente se obtendrán registros de todas las carreras. Solo aparecerán las que presenten procesos en la tabla
--         DETALLE_PRESTAMO_MENSUAL.

--         Como la construcción es a partir de la tabla DETALLE_PRESTAMO_MENSUAL donde el unico identificador de carrera es su descripción, los montos a calcular
--         no serán robustos la existencia de 2 o más carreras con igual nombre. Esto podría ser aun peor si el largo de la descripción se acortase por limite d
--         caracteres. Por suerte, en la tabla DETALLE_PRESTAMO_MENSUAL, el límite definido es "carrera VARCHAR2(100) NOT NULL", mientras que en la tabla
--         carrera es "descripcion VARCHAR2 (50) NOT NULL"; así que esto último no debería ocurrir.

--         Adicionalmente, la imagen de ejemplo dice "TOTAL_DEVOL_EN_PLAZO", pero el enunciado habla de alumnos que devolvieron en plazo. Bien podría
--         hacer el calculo con un conteo único de alumnos, como bien podría hacerlo por un conteo de prestamos. Considero que la primera forma respeta mejor
--         la solicitud del enunciado mientras que la segunda respeta mejor el título del campo a generar. Al respecto, consideraré la primera versión.

--      4. Para los campos agrupados, no queda claro se se deben computar a partir de tablas originales o de la tabla DETALLE_PRESTAMO_MENSUAL, tampoco queda claro si deben
--         ser computados considerando el mismo horizonte del proceso del caso 1, es decir, sólo los prestamos iniciados en el mes del proceso, pero el año
--         anterior al proceso. Al revisar la imagen, se concluye que:
--         - El campo TOTAL_ALUMNOS_CARRERA se obtiene sin la restricción temporal de procesos. Esto se validó haciendo la subquery de conteo total de alumnos
--           distintos por carrera. 
--         - El campo TOTAL_ALUMNOS_SOLICITA_LIBRO, parece obtenido filtrando los prestamos por proceso. Esto se validó con la carrera 130 'Comunicacion
--           audiovisual'. El total de prestamos de alumnos distintos de esa carrera es 3. El total de prestamos sin distinguir alumnos es 11. Ninguno de 
--           esos valores coincide con el mostrado en el ejemplo que es 1. Por lo tanto, el monto se debe obtener restringuiendo por prceso. En la Figura 2 
--           (caso 2) se puede ver sólo 1 registro de esa carrera. El problema es que esa figura parece recortada ya que los correlativos se saltan del 15 al 21.
--           Entonces no es posible asumir que no existan otros registros de esa carrera. 
--           Otra consideración relevante, es que el conteo de alumnos es por el campo alumno, que es un texto, de modo que si existen
--           2 alumnos con igual nombre, apellido paterno y apellido materno, se contarán como 1 solo alumno.
--         - El campo TOTAL_DEVOL_EN_PLAZO también parece obtenido bajo restricción temporal de proceso. La unica carrera de la Figura 2 (caso 2) que registra
--           préstamo devuelto en plazo es 'Tec. aduciovisual', y justamente esa es la única que tiene valor distinto de 0 en la Figura 3 (caso 3).
--         - Por homologación, el campo TOTAL_DEVOL_FUERA_PLAZO también se obtiene con la restricción temporal de procesos.
--         - Finalmente el campo VALOR_TOTAL_MULTA también se parece ser obtenido con la restricción temporal de proceso ya que la carrera 'Tec. de enfermería'
--           tiene valor 3 en TOTAL_DEVOL_FUERA_PLAZO y 9000 en VALOR_TOTAL_MULTA, y justamente al sumar la multa de los 3 prestamos
--           fuera de plazo de la Figura 2 (caso 2), se obtiene el valor 9000.
--         
--       5. El enunciado sólo especifica un orden por carrera, pero en el futuro cuando existan muchos procesos registrados, existirán varios registros de la misma 
--          carrera en esta vista. Eso dificultaría la generación del CORRELATIVO ordenado de registros ya que no hay una forma determinística de saber qué
--          carrera-proceso se mostrará antes. Para resolver esto se incluye la fecha del proceso en el ordenamiento general y el ordenamiento del correlativo.
-- ============================================================

-- PARTE 1: Creación de Vista

create or replace view VW_RESUMEN_PRESTAMO_MENSUAL as

select 
    row_number() over (
        order by dpm.carrera, to_date(dpm.fecha_proceso, 'MM/YYYY')
    ) as CORRELATIVO,
    
    dpm.fecha_proceso,
    dpm.carrera,
    
    (select count(distinct(a.alumnoid))
     from syn_alumno a
     inner join syn_carrera c on a.carreraid = c.carreraid
     where c.descripcion = dpm.carrera
    ) as TOTAL_ALUMNOS_CARRERA,

    count(distinct(dpm.alumno)) as TOTAL_ALUMNOS_SOLICITA_LIBRO,

    count(distinct
        case
            when dpm.dias_atraso_devolucion = 0 then dpm.alumno        
        end
    ) as TOTAL_DEVOL_EN_PLAZO,

    count(distinct
        case
            when dpm.dias_atraso_devolucion > 0 then dpm.alumno        
        end
    ) as TOTAL_DEVOL_FUERA_PLAZO,

    sum(dpm.valor_multa) as VALOR_TOTAL_MULTA

from syn_detalle_prestamo_mensual dpm
group by dpm.fecha_proceso, dpm.carrera
order by dpm.carrera asc, to_date(dpm.fecha_proceso, 'MM/YYYY')
with read only
;

-- Creación de sinónimo privado para la vista de uso interno
create or replace synonym syn_resumen_prestamo_mensual
for VW_RESUMEN_PRESTAMO_MENSUAL;


-- Verificación
select * from syn_resumen_prestamo_mensual order by correlativo;


-- PARTE 2: Creación de Índices.
-- Como se trata de una labor administrativa más que de consulta de información, se crearán los índices sobre las tablas originales y no usando sus
-- sinónimos. Además que el usuario PRY2205_USER1 es justamente el dueño del esquema donde están estas tablas

-- Generación del plan sin índices
EXPLAIN PLAN FOR
select * from syn_resumen_prestamo_mensual;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

-- Resultado Plan sin índices:

        --Plan hash value: 4101296517
        -- 
        ------------------------------------------------------------------------------------------------------
        --| Id  | Operation            | Name                        | Rows  | Bytes | Cost (%CPU)| Time     |
        ------------------------------------------------------------------------------------------------------
        --|   0 | SELECT STATEMENT     |                             |     1 |   135 |    10  (20)| 00:00:01 |
        --|   1 |  SORT GROUP BY       |                             |     1 |    39 |            |          |
        --|*  2 |   HASH JOIN          |                             |     4 |   156 |     6   (0)| 00:00:01 |
        --|*  3 |    TABLE ACCESS FULL | CARRERA                     |     1 |    31 |     3   (0)| 00:00:01 |
        --|   4 |    TABLE ACCESS FULL | ALUMNO                      |   100 |   800 |     3   (0)| 00:00:01 |
        --|   5 |  VIEW                | VW_RESUMEN_PRESTAMO_MENSUAL |     1 |   135 |    10  (20)| 00:00:01 |
        --|   6 |   WINDOW SORT        |                             |     1 |   135 |    10  (20)| 00:00:01 |
        --|   7 |    HASH GROUP BY     |                             |     1 |   135 |    10  (20)| 00:00:01 |
        --|   8 |     TABLE ACCESS FULL| DETALLE_PRESTAMO_MENSUAL    |     1 |   135 |     2   (0)| 00:00:01 |
        ------------------------------------------------------------------------------------------------------
        -- 
        --Predicate Information (identified by operation id):
        -----------------------------------------------------
        -- 
        --   2 - access("A"."CARRERAID"="C"."CARRERAID")
        --   3 - filter("C"."DESCRIPCION"=:B1)

-- Para crear índices debemos considerar la consulta de la Parte 1, ya que en ella se define la vista creada.
-- Esta subconsulta relaciona las tablas alumno y carrera mediante un INNER JOIN sobre carreraid y filtra por 
-- descripcion de carrera. Estas operaciones justifican la creación de índices compuestos sobre ambas tablas.

-- Índice compuesto sobre descripcion y carreraid en tabla carrera.
-- La primera columna facilita el filtrado por descripción,
-- mientras que la segunda permite obtener el identificador
-- necesario para realizar el JOIN sin acceder a la tabla.
CREATE INDEX idx_carrera_desc_id
ON carrera(descripcion, carreraid);

-- Validemos el plan nuevamente para verificar la mejora antes de incorporar el siguiente índice.
EXPLAIN PLAN FOR
select * from syn_resumen_prestamo_mensual;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

-- Resultado Plan con índice idx_carrera_desc_id:

        --Plan hash value: 1228106030
        -- 
        ------------------------------------------------------------------------------------------------------
        --| Id  | Operation            | Name                        | Rows  | Bytes | Cost (%CPU)| Time     |
        ------------------------------------------------------------------------------------------------------
        --|   0 | SELECT STATEMENT     |                             |     1 |   135 |     7  (29)| 00:00:01 |
        --|   1 |  SORT GROUP BY       |                             |     1 |    39 |            |          |
        --|   2 |   NESTED LOOPS SEMI  |                             |     4 |   156 |     3   (0)| 00:00:01 |
        --|   3 |    TABLE ACCESS FULL | ALUMNO                      |   100 |   800 |     3   (0)| 00:00:01 |
        --|*  4 |    INDEX RANGE SCAN  | IDX_CARRERA_DESC_ID         |     1 |    31 |     0   (0)| 00:00:01 |
        --|   5 |  VIEW                | VW_RESUMEN_PRESTAMO_MENSUAL |     1 |   135 |     7  (29)| 00:00:01 |
        --|   6 |   WINDOW SORT        |                             |     1 |   135 |     7  (29)| 00:00:01 |
        --|   7 |    HASH GROUP BY     |                             |     1 |   135 |     7  (29)| 00:00:01 |
        --|   8 |     TABLE ACCESS FULL| DETALLE_PRESTAMO_MENSUAL    |     1 |   135 |     2   (0)| 00:00:01 |
        ------------------------------------------------------------------------------------------------------
        -- 
        --Predicate Information (identified by operation id):
        -----------------------------------------------------
        -- 
        --   4 - access("C"."DESCRIPCION"=:B1 AND "A"."CARRERAID"="C"."CARRERAID")

-- Vemos entonces que la estimación de costo del plan se redujo de 10 a 7.

-- Índice compuesto de carreraid y alumnoid en tabla alumno. Este índice compuesto nuevamente facilita el filtrado por carreraid, y luego la recuperación del valor alumnoid.
-- De este modo, el plan puede obtener los valores filtrados sin necesidad de consultar la tabla.
CREATE INDEX idx_alumno_carrera_id
ON alumno(carreraid, alumnoid);

-- Validemos el plan nuevamente para verificar la mejora con ambos índices ya incorporados.
EXPLAIN PLAN FOR
select * from syn_resumen_prestamo_mensual;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

-- Resultado Plan con índice idx_carrera_desc_id y idx_alumno_carrera_id:

        --Plan hash value: 2686139925
        -- 
        ------------------------------------------------------------------------------------------------------
        --| Id  | Operation            | Name                        | Rows  | Bytes | Cost (%CPU)| Time     |
        ------------------------------------------------------------------------------------------------------
        --|   0 | SELECT STATEMENT     |                             |     1 |   135 |     5  (40)| 00:00:01 |
        --|   1 |  SORT GROUP BY       |                             |     1 |    39 |            |          |
        --|   2 |   NESTED LOOPS SEMI  |                             |     4 |   156 |     1   (0)| 00:00:01 |
        --|   3 |    INDEX FULL SCAN   | IDX_ALUMNO_CARRERA_ID       |   100 |   800 |     1   (0)| 00:00:01 |
        --|*  4 |    INDEX RANGE SCAN  | IDX_CARRERA_DESC_ID         |     1 |    31 |     0   (0)| 00:00:01 |
        --|   5 |  VIEW                | VW_RESUMEN_PRESTAMO_MENSUAL |     1 |   135 |     5  (40)| 00:00:01 |
        --|   6 |   WINDOW SORT        |                             |     1 |   135 |     5  (40)| 00:00:01 |
        --|   7 |    HASH GROUP BY     |                             |     1 |   135 |     5  (40)| 00:00:01 |
        --|   8 |     TABLE ACCESS FULL| DETALLE_PRESTAMO_MENSUAL    |     1 |   135 |     2   (0)| 00:00:01 |
        ------------------------------------------------------------------------------------------------------
        -- 
        --Predicate Information (identified by operation id):
        -----------------------------------------------------
        -- 
        --   4 - access("C"."DESCRIPCION"=:B1 AND "A"."CARRERAID"="C"."CARRERAID")
        
-- Se verifica que nuevamente el costo estimado se redujo de 7 a 5.