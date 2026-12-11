-- ============================================================================
-- TECHANDES - BASE DE DATOS DISTRIBUIDA SIMULADA (SQL SERVER)
-- Estudiante: Jafet Eliut Marquez Villarroel
-- Fase 1: Creacion de los Nodos (Nodo_Sierra y Nodo_Costa)
-- Fase 2: Esquema y Fragmentacion Horizontal + Vertical
-- ============================================================================

USE master;
GO

-- Limpieza preventiva para re-ejecucion limpia
IF DB_ID('Nodo_Sierra') IS NOT NULL
BEGIN
    ALTER DATABASE Nodo_Sierra SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE Nodo_Sierra;
END
GO

IF DB_ID('Nodo_Costa') IS NOT NULL
BEGIN
    ALTER DATABASE Nodo_Costa SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE Nodo_Costa;
END
GO

IF DB_ID('Nodo_Oriente') IS NOT NULL
BEGIN
    ALTER DATABASE Nodo_Oriente SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE Nodo_Oriente;
END
GO

-- ----------------------------------------------------------------------------
-- FASE 1: CREACION DE LOS NODOS REGIONALES
-- ----------------------------------------------------------------------------
CREATE DATABASE Nodo_Sierra;
GO

CREATE DATABASE Nodo_Costa;
GO

-- Verificacion de creacion de nodos
SELECT name AS Nodo, state_desc AS Estado, create_date AS FechaCreacion
FROM sys.databases
WHERE name IN ('Nodo_Sierra', 'Nodo_Costa')
ORDER BY name;
GO

-- ----------------------------------------------------------------------------
-- FASE 2: FRAGMENTACION HORIZONTAL Y VERTICAL EN NODO_SIERRA
-- ----------------------------------------------------------------------------
USE Nodo_Sierra;
GO

-- Fragmento Vertical 1 (Operativo) - Solo empleados de Region Sierra
CREATE TABLE dbo.Empleados_Operativa (
    ID      INT          NOT NULL PRIMARY KEY,
    Nombre  VARCHAR(100) NOT NULL,
    Cedula  VARCHAR(10)  NOT NULL UNIQUE,
    Region  VARCHAR(20)  NOT NULL CONSTRAINT CK_Sierra_Region CHECK (Region = 'Sierra')
);
GO

-- Fragmento Vertical 2 (Confidencial) - Aislado del acceso operativo diario
CREATE TABLE dbo.Empleados_Confidencial (
    ID              INT            NOT NULL PRIMARY KEY,
    Salario         DECIMAL(10, 2) NOT NULL CONSTRAINT CK_Sierra_Salario CHECK (Salario > 0),
    HistorialMedico VARCHAR(250)   NOT NULL,
    CONSTRAINT FK_Sierra_Conf_Op FOREIGN KEY (ID) REFERENCES dbo.Empleados_Operativa(ID)
);
GO

-- Carga inicial de empleados de la Region Sierra
INSERT INTO dbo.Empleados_Operativa (ID, Nombre, Cedula, Region) VALUES
    (101, 'Andres Morales',  '0604128931', 'Sierra'),
    (102, 'Valeria Paredes', '1721849302', 'Sierra'),
    (103, 'Mateo Cevallos',  '1803951247', 'Sierra');

INSERT INTO dbo.Empleados_Confidencial (ID, Salario, HistorialMedico) VALUES
    (101, 1850.00, 'Sin alergias conocidas; revision anual 2026 normal'),
    (102, 2100.00, 'Miopia leve; usa lentes correctivos'),
    (103, 1620.00, 'Alergia estacional leve; apto para labores');
GO

-- ----------------------------------------------------------------------------
-- FASE 2: FRAGMENTACION HORIZONTAL Y VERTICAL EN NODO_COSTA
-- ----------------------------------------------------------------------------
USE Nodo_Costa;
GO

-- Fragmento Vertical 1 (Operativo) - Solo empleados de Region Costa
CREATE TABLE dbo.Empleados_Operativa (
    ID      INT          NOT NULL PRIMARY KEY,
    Nombre  VARCHAR(100) NOT NULL,
    Cedula  VARCHAR(10)  NOT NULL UNIQUE,
    Region  VARCHAR(20)  NOT NULL CONSTRAINT CK_Costa_Region CHECK (Region = 'Costa')
);
GO

-- Fragmento Vertical 2 (Confidencial) - Aislado del acceso operativo diario
CREATE TABLE dbo.Empleados_Confidencial (
    ID              INT            NOT NULL PRIMARY KEY,
    Salario         DECIMAL(10, 2) NOT NULL CONSTRAINT CK_Costa_Salario CHECK (Salario > 0),
    HistorialMedico VARCHAR(250)   NOT NULL,
    CONSTRAINT FK_Costa_Conf_Op FOREIGN KEY (ID) REFERENCES dbo.Empleados_Operativa(ID)
);
GO

-- Carga inicial de empleados de la Region Costa
INSERT INTO dbo.Empleados_Operativa (ID, Nombre, Cedula, Region) VALUES
    (201, 'Camila Mendoza',  '0925418763', 'Costa'),
    (202, 'Diego Zambrano',  '1206784321', 'Costa'),
    (203, 'Lucia Villacres', '1314892056', 'Costa');

INSERT INTO dbo.Empleados_Confidencial (ID, Salario, HistorialMedico) VALUES
    (201, 1950.00, 'Sin antecedentes relevantes; examen ocupacional vigente'),
    (202, 2250.00, 'Hipertension controlada; control semestral'),
    (203, 1740.00, 'Alergia a penicilina; apta para labores');
GO

-- Verificacion de fragmentos por nodo
SELECT 'Nodo_Sierra - Operativa' AS Fragmento, ID, Nombre, Cedula, Region
FROM Nodo_Sierra.dbo.Empleados_Operativa;

SELECT 'Nodo_Sierra - Confidencial' AS Fragmento, ID, Salario, HistorialMedico
FROM Nodo_Sierra.dbo.Empleados_Confidencial;

SELECT 'Nodo_Costa - Operativa' AS Fragmento, ID, Nombre, Cedula, Region
FROM Nodo_Costa.dbo.Empleados_Operativa;

SELECT 'Nodo_Costa - Confidencial' AS Fragmento, ID, Salario, HistorialMedico
FROM Nodo_Costa.dbo.Empleados_Confidencial;
GO

-- Prueba de error: intentar insertar un empleado de Costa en Nodo_Sierra
BEGIN TRY
    INSERT INTO Nodo_Sierra.dbo.Empleados_Operativa (ID, Nombre, Cedula, Region)
    VALUES (199, 'Prueba Fuera de Region', '0999999999', 'Costa');
END TRY
BEGIN CATCH
    SELECT
        ERROR_NUMBER()  AS CodigoError,
        ERROR_MESSAGE() AS MensajeError;
END CATCH;
GO

-- ============================================================================
-- FASE 3: TRANSPARENCIA DE LOCALIZACION Y REPLICACION DE CATALOGOS
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 3.1 TRANSPARENCIA DE DISTRIBUCION (Vista_Global_Empleados en Nodo_Sierra)
-- Reconstruye verticalmente (INNER JOIN) y horizontalmente (UNION ALL)
-- ----------------------------------------------------------------------------
USE Nodo_Sierra;
GO

IF OBJECT_ID('dbo.Vista_Global_Empleados', 'V') IS NOT NULL
    DROP VIEW dbo.Vista_Global_Empleados;
GO

CREATE VIEW dbo.Vista_Global_Empleados AS
SELECT
    O.ID,
    O.Nombre,
    O.Cedula,
    O.Region,
    C.Salario,
    C.HistorialMedico
FROM Nodo_Sierra.dbo.Empleados_Operativa AS O
INNER JOIN Nodo_Sierra.dbo.Empleados_Confidencial AS C
    ON O.ID = C.ID

UNION ALL

SELECT
    O.ID,
    O.Nombre,
    O.Cedula,
    O.Region,
    C.Salario,
    C.HistorialMedico
FROM Nodo_Costa.dbo.Empleados_Operativa AS O
INNER JOIN Nodo_Costa.dbo.Empleados_Confidencial AS C
    ON O.ID = C.ID;
GO

-- Consulta transparente: el analista no ve nodos ni tablas fragmentadas
SELECT *
FROM dbo.Vista_Global_Empleados
ORDER BY ID;
GO

-- ----------------------------------------------------------------------------
-- 3.2 REPLICACION TOTAL DE CATALOGOS (Tabla Departamentos en ambos nodos)
-- ----------------------------------------------------------------------------
USE Nodo_Sierra;
GO

IF OBJECT_ID('dbo.Departamentos', 'U') IS NOT NULL
    DROP TABLE dbo.Departamentos;
GO

CREATE TABLE dbo.Departamentos (
    DeptoID            INT          NOT NULL PRIMARY KEY,
    NombreDepartamento VARCHAR(100) NOT NULL
);
GO

USE Nodo_Costa;
GO

IF OBJECT_ID('dbo.Departamentos', 'U') IS NOT NULL
    DROP TABLE dbo.Departamentos;
GO

CREATE TABLE dbo.Departamentos (
    DeptoID            INT          NOT NULL PRIMARY KEY,
    NombreDepartamento VARCHAR(100) NOT NULL
);
GO

-- Trigger sincrono en Nodo_Sierra para INSERT, UPDATE y DELETE (manejo por conjuntos)
USE Nodo_Sierra;
GO

IF OBJECT_ID('dbo.tr_Replicar_Departamentos_Costa', 'TR') IS NOT NULL
    DROP TRIGGER dbo.tr_Replicar_Departamentos_Costa;
GO

CREATE TRIGGER dbo.tr_Replicar_Departamentos_Costa
ON dbo.Departamentos
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Caso DELETE: filas presentes en deleted y ausentes en inserted
    IF EXISTS (SELECT 1 FROM deleted) AND NOT EXISTS (SELECT 1 FROM inserted)
    BEGIN
        DELETE C
        FROM Nodo_Costa.dbo.Departamentos AS C
        INNER JOIN deleted AS D
            ON C.DeptoID = D.DeptoID;
    END

    -- Caso UPDATE: filas presentes en inserted y en deleted
    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        UPDATE C
        SET C.NombreDepartamento = I.NombreDepartamento
        FROM Nodo_Costa.dbo.Departamentos AS C
        INNER JOIN inserted AS I
            ON C.DeptoID = I.DeptoID;
    END

    -- Caso INSERT: filas presentes en inserted y ausentes en deleted
    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO Nodo_Costa.dbo.Departamentos (DeptoID, NombreDepartamento)
        SELECT I.DeptoID, I.NombreDepartamento
        FROM inserted AS I
        WHERE NOT EXISTS (
            SELECT 1
            FROM Nodo_Costa.dbo.Departamentos AS C
            WHERE C.DeptoID = I.DeptoID
        );
    END
END;
GO

-- Prueba 1: INSERT multi-fila en Nodo_Sierra -> se replica inmediatamente a Nodo_Costa
INSERT INTO Nodo_Sierra.dbo.Departamentos (DeptoID, NombreDepartamento) VALUES
    (1, 'Talento Humano'),
    (2, 'Ingenieria de Datos'),
    (3, 'Finanzas'),
    (4, 'Soporte Operativo');
GO

SELECT 'Despues de INSERT - Sierra' AS Origen, DeptoID, NombreDepartamento
FROM Nodo_Sierra.dbo.Departamentos ORDER BY DeptoID;

SELECT 'Despues de INSERT - Costa' AS Origen, DeptoID, NombreDepartamento
FROM Nodo_Costa.dbo.Departamentos ORDER BY DeptoID;
GO

-- Prueba 2: UPDATE en Nodo_Sierra -> se replica inmediatamente a Nodo_Costa
UPDATE Nodo_Sierra.dbo.Departamentos
SET NombreDepartamento = 'Ingenieria de Datos e IA'
WHERE DeptoID = 2;
GO

SELECT 'Despues de UPDATE - Sierra' AS Origen, DeptoID, NombreDepartamento
FROM Nodo_Sierra.dbo.Departamentos ORDER BY DeptoID;

SELECT 'Despues de UPDATE - Costa' AS Origen, DeptoID, NombreDepartamento
FROM Nodo_Costa.dbo.Departamentos ORDER BY DeptoID;
GO

-- Prueba 3: DELETE en Nodo_Sierra -> se replica inmediatamente a Nodo_Costa
DELETE FROM Nodo_Sierra.dbo.Departamentos
WHERE DeptoID = 4;
GO

SELECT 'Despues de DELETE - Sierra' AS Origen, DeptoID, NombreDepartamento
FROM Nodo_Sierra.dbo.Departamentos ORDER BY DeptoID;

SELECT 'Despues de DELETE - Costa' AS Origen, DeptoID, NombreDepartamento
FROM Nodo_Costa.dbo.Departamentos ORDER BY DeptoID;
GO

-- ============================================================================
-- FASE 4: SIMULACION DEL PROTOCOLO DE COMPROMISO DE DOS FASES (2PC)
-- Contratacion atomica en Nodo_Costa (Operativa + Confidencial)
-- ============================================================================

USE Nodo_Sierra;
GO

-- Tabla de bitacora de transacciones 2PC (mejora propia para auditar COMMIT y ABORT)
IF OBJECT_ID('dbo.Auditoria_2PC', 'U') IS NOT NULL
    DROP TABLE dbo.Auditoria_2PC;
GO

CREATE TABLE dbo.Auditoria_2PC (
    LogID       INT IDENTITY(1,1) PRIMARY KEY,
    FechaEvento DATETIME2(0)  NOT NULL DEFAULT SYSDATETIME(),
    EmpleadoID  INT           NOT NULL,
    Decision2PC VARCHAR(10)   NOT NULL,
    Detalle     VARCHAR(300)  NOT NULL
);
GO

-- ----------------------------------------------------------------------------
-- PRUEBA 1 (EXITO -> COMMIT): Contratacion valida en Nodo_Costa
-- ----------------------------------------------------------------------------
DECLARE @ID_Ok INT = 204;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Fase 1 (Preparacion): insertar en ambos fragmentos de Nodo_Costa
    INSERT INTO Nodo_Costa.dbo.Empleados_Operativa (ID, Nombre, Cedula, Region)
    VALUES (@ID_Ok, 'Fernando Ortiz', '0931456789', 'Costa');

    INSERT INTO Nodo_Costa.dbo.Empleados_Confidencial (ID, Salario, HistorialMedico)
    VALUES (@ID_Ok, 2050.00, 'Sin alergias; examen de ingreso aprobado');

    -- Fase 2 (Decision): ambos participantes listos -> COMMIT global
    COMMIT TRANSACTION;

    INSERT INTO Nodo_Sierra.dbo.Auditoria_2PC (EmpleadoID, Decision2PC, Detalle)
    VALUES (@ID_Ok, 'COMMIT', 'Contratacion confirmada en Operativa y Confidencial de Nodo_Costa');

    PRINT '2PC EXITO: Transaccion confirmada (COMMIT) para Empleado ID = 204.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    DECLARE @MsgOk VARCHAR(300) = ERROR_MESSAGE();
    INSERT INTO Nodo_Sierra.dbo.Auditoria_2PC (EmpleadoID, Decision2PC, Detalle)
    VALUES (@ID_Ok, 'ABORT', @MsgOk);

    PRINT '2PC ABORT: ' + @MsgOk;
END CATCH;
GO

-- Verificar que ID 204 quedo en ambos fragmentos y en Vista_Global_Empleados
SELECT 'Costa Operativa (post-COMMIT)' AS Verificacion, ID, Nombre, Cedula, Region
FROM Nodo_Costa.dbo.Empleados_Operativa WHERE ID = 204;

SELECT 'Costa Confidencial (post-COMMIT)' AS Verificacion, ID, Salario, HistorialMedico
FROM Nodo_Costa.dbo.Empleados_Confidencial WHERE ID = 204;
GO

-- ----------------------------------------------------------------------------
-- PRUEBA 2 (FALLO POR VALIDACION -> ROLLBACK): Salario negativo en Confidencial
-- La insercion operativa tiene exito, pero Confidencial viola CK_Costa_Salario
-- ----------------------------------------------------------------------------
DECLARE @ID_FailSal INT = 205;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Fase 1 (Preparacion): Operativa pasa sin problemas
    INSERT INTO Nodo_Costa.dbo.Empleados_Operativa (ID, Nombre, Cedula, Region)
    VALUES (@ID_FailSal, 'Gabriela Rojas', '0944556677', 'Costa');

    -- Confidencial falla intencionalmente (Salario <= 0)
    INSERT INTO Nodo_Costa.dbo.Empleados_Confidencial (ID, Salario, HistorialMedico)
    VALUES (@ID_FailSal, -500.00, 'Examen de ingreso pendiente');

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    DECLARE @MsgFailSal VARCHAR(300) = ERROR_MESSAGE();
    INSERT INTO Nodo_Sierra.dbo.Auditoria_2PC (EmpleadoID, Decision2PC, Detalle)
    VALUES (@ID_FailSal, 'ABORT', @MsgFailSal);

    SELECT
        'ROLLBACK por validacion de salario' AS Escenario,
        ERROR_NUMBER() AS CodigoError,
        @MsgFailSal    AS MensajeError;
END CATCH;
GO

-- Confirmar que NO quedo registro huerfano (ID 205 no debe existir en ninguna tabla)
SELECT 'Verificacion huerfanos ID 205 en Operativa' AS Verificacion, COUNT(*) AS FilasEncontradas
FROM Nodo_Costa.dbo.Empleados_Operativa WHERE ID = 205;

SELECT 'Verificacion huerfanos ID 205 en Confidencial' AS Verificacion, COUNT(*) AS FilasEncontradas
FROM Nodo_Costa.dbo.Empleados_Confidencial WHERE ID = 205;
GO

-- ----------------------------------------------------------------------------
-- PRUEBA 3 (FALLO POR ID DUPLICADO -> ROLLBACK): Conflicto de clave primaria
-- ----------------------------------------------------------------------------
DECLARE @ID_FailDup INT = 204; -- ID ya existente

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO Nodo_Costa.dbo.Empleados_Operativa (ID, Nombre, Cedula, Region)
    VALUES (@ID_FailDup, 'Empleado Duplicado', '0988776655', 'Costa');

    INSERT INTO Nodo_Costa.dbo.Empleados_Confidencial (ID, Salario, HistorialMedico)
    VALUES (@ID_FailDup, 1800.00, 'Sin novedades');

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    DECLARE @MsgFailDup VARCHAR(300) = ERROR_MESSAGE();
    INSERT INTO Nodo_Sierra.dbo.Auditoria_2PC (EmpleadoID, Decision2PC, Detalle)
    VALUES (@ID_FailDup, 'ABORT', @MsgFailDup);

    SELECT
        'ROLLBACK por ID duplicado' AS Escenario,
        ERROR_NUMBER() AS CodigoError,
        @MsgFailDup    AS MensajeError;
END CATCH;
GO

-- Estado final de la bitacora 2PC y vista global
SELECT LogID, FechaEvento, EmpleadoID, Decision2PC, Detalle
FROM Nodo_Sierra.dbo.Auditoria_2PC
ORDER BY LogID;

SELECT ID, Nombre, Cedula, Region, Salario
FROM Nodo_Sierra.dbo.Vista_Global_Empleados
ORDER BY ID;
GO

-- ============================================================================
-- MEJORAS PROPIAS (REPLICACION PARCIAL, SEGURIDAD RBAC Y RENDIMIENTO)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- MEJORA 1: REPLICACION PARCIAL SELECTIVA (Tabla Politicas_RRHH)
-- Solo se replican hacia Nodo_Costa las politicas con Alcance 'Nacional' o 'Costa'.
-- Las politicas 'Solo_Sierra' permanecen unicamente en Nodo_Sierra.
-- ----------------------------------------------------------------------------
USE Nodo_Sierra;
GO

IF OBJECT_ID('dbo.Politicas_RRHH', 'U') IS NOT NULL
    DROP TABLE dbo.Politicas_RRHH;
GO

CREATE TABLE dbo.Politicas_RRHH (
    PoliticaID INT          NOT NULL PRIMARY KEY,
    Titulo     VARCHAR(100) NOT NULL,
    Alcance    VARCHAR(20)  NOT NULL
        CONSTRAINT CK_Pol_Alcance_S CHECK (Alcance IN ('Nacional', 'Solo_Sierra', 'Costa'))
);
GO

USE Nodo_Costa;
GO

IF OBJECT_ID('dbo.Politicas_RRHH', 'U') IS NOT NULL
    DROP TABLE dbo.Politicas_RRHH;
GO

CREATE TABLE dbo.Politicas_RRHH (
    PoliticaID INT          NOT NULL PRIMARY KEY,
    Titulo     VARCHAR(100) NOT NULL,
    Alcance    VARCHAR(20)  NOT NULL
        CONSTRAINT CK_Pol_Alcance_C CHECK (Alcance IN ('Nacional', 'Costa'))
);
GO

USE Nodo_Sierra;
GO

IF OBJECT_ID('dbo.tr_Replicar_Politicas_Parcial', 'TR') IS NOT NULL
    DROP TRIGGER dbo.tr_Replicar_Politicas_Parcial;
GO

CREATE TRIGGER dbo.tr_Replicar_Politicas_Parcial
ON dbo.Politicas_RRHH
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Eliminar en Costa las filas borradas o cuyo alcance paso a Solo_Sierra
    DELETE C
    FROM Nodo_Costa.dbo.Politicas_RRHH AS C
    WHERE EXISTS (
        SELECT 1 FROM deleted AS D
        WHERE D.PoliticaID = C.PoliticaID
    )
    AND NOT EXISTS (
        SELECT 1 FROM inserted AS I
        WHERE I.PoliticaID = C.PoliticaID
          AND I.Alcance IN ('Nacional', 'Costa')
    );

    -- Actualizar en Costa las filas que siguen siendo Nacional o Costa
    UPDATE C
    SET C.Titulo = I.Titulo,
        C.Alcance = I.Alcance
    FROM Nodo_Costa.dbo.Politicas_RRHH AS C
    INNER JOIN inserted AS I
        ON C.PoliticaID = I.PoliticaID
    WHERE I.Alcance IN ('Nacional', 'Costa');

    -- Insertar en Costa solo las nuevas filas Nacional o Costa
    INSERT INTO Nodo_Costa.dbo.Politicas_RRHH (PoliticaID, Titulo, Alcance)
    SELECT I.PoliticaID, I.Titulo, I.Alcance
    FROM inserted AS I
    WHERE I.Alcance IN ('Nacional', 'Costa')
      AND NOT EXISTS (
          SELECT 1 FROM Nodo_Costa.dbo.Politicas_RRHH AS C
          WHERE C.PoliticaID = I.PoliticaID
      );
END;
GO

-- Prueba de replicacion parcial (4 filas en Sierra -> solo 3 llegan a Costa)
INSERT INTO Nodo_Sierra.dbo.Politicas_RRHH (PoliticaID, Titulo, Alcance) VALUES
    (1, 'Codigo de Etica Corporativo',      'Nacional'),
    (2, 'Bono por Altura y Clima Andino',   'Solo_Sierra'),
    (3, 'Protocolo de Teletrabajo Hibrido', 'Nacional'),
    (4, 'Horario de Temporada Costera',     'Costa');
GO

SELECT 'Sierra (todas: 4)' AS Nodo, PoliticaID, Titulo, Alcance
FROM Nodo_Sierra.dbo.Politicas_RRHH ORDER BY PoliticaID;

SELECT 'Costa (parcial: 3)' AS Nodo, PoliticaID, Titulo, Alcance
FROM Nodo_Costa.dbo.Politicas_RRHH ORDER BY PoliticaID;
GO

-- ----------------------------------------------------------------------------
-- MEJORA 2: AISLAMIENTO REAL DE PRIVACIDAD (RBAC - Permisos Minimos)
-- El usuario Analista_Operativo puede leer Empleados_Operativa pero tiene
-- bloqueado el acceso a Empleados_Confidencial (sueldos e historial medico).
-- ----------------------------------------------------------------------------
USE Nodo_Sierra;
GO

IF DATABASE_PRINCIPAL_ID('Analista_Operativo') IS NOT NULL
    DROP USER Analista_Operativo;
GO

CREATE USER Analista_Operativo WITHOUT LOGIN;
GRANT SELECT ON dbo.Empleados_Operativa TO Analista_Operativo;
DENY  SELECT ON dbo.Empleados_Confidencial TO Analista_Operativo;
GO

-- Prueba como Analista_Operativo
EXECUTE AS USER = 'Analista_Operativo';

SELECT 'Acceso permitido a Operativa' AS Prueba, ID, Nombre, Cedula, Region
FROM dbo.Empleados_Operativa;

BEGIN TRY
    SELECT ID, Salario, HistorialMedico
    FROM dbo.Empleados_Confidencial;
END TRY
BEGIN CATCH
    SELECT
        'Acceso bloqueado a Confidencial' AS Prueba,
        ERROR_NUMBER()  AS CodigoError,
        ERROR_MESSAGE() AS MensajeError;
END CATCH;

REVERT;
GO

-- ----------------------------------------------------------------------------
-- MEJORA 3: MEDICION DE RENDIMIENTO E INDICE EN FRAGMENTO CONFIDENCIAL
-- Carga temporal de 5,000 empleados por nodo (10,000 en total) para medir
-- lecturas logicas antes y despues de un indice no agrupado sobre Salario.
-- Al final se revierten los datos sinteticos para dejar los 7 empleados reales.
-- ----------------------------------------------------------------------------
USE Nodo_Sierra;
GO

-- Insertar 5,000 filas sinteticas por nodo (IDs 10001..15000 en Sierra y 20001..25000 en Costa)
;WITH Nums AS (
    SELECT TOP (5000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT INTO Nodo_Sierra.dbo.Empleados_Operativa (ID, Nombre, Cedula, Region)
SELECT 10000 + n, CONCAT('Emp_Sierra_', n), RIGHT(CONCAT('0600000000', n), 10), 'Sierra'
FROM Nums;

;WITH Nums AS (
    SELECT TOP (5000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT INTO Nodo_Sierra.dbo.Empleados_Confidencial (ID, Salario, HistorialMedico)
SELECT 10000 + n, CAST(800 + (n % 3000) AS DECIMAL(10,2)), 'Registro sintetico de prueba'
FROM Nums;

;WITH Nums AS (
    SELECT TOP (5000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT INTO Nodo_Costa.dbo.Empleados_Operativa (ID, Nombre, Cedula, Region)
SELECT 20000 + n, CONCAT('Emp_Costa_', n), RIGHT(CONCAT('0900000000', n), 10), 'Costa'
FROM Nums;

;WITH Nums AS (
    SELECT TOP (5000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT INTO Nodo_Costa.dbo.Empleados_Confidencial (ID, Salario, HistorialMedico)
SELECT 20000 + n, CAST(800 + (n % 3000) AS DECIMAL(10,2)), 'Registro sintetico de prueba'
FROM Nums;
GO

-- Medicion ANTES de crear indices (consulta por rango salarial alto en la vista global)
PRINT '=== MEDICION ANTES DE INDICE ===';
SET STATISTICS IO ON;
SET STATISTICS TIME ON;

SELECT COUNT(*) AS EmpleadosAltoSalario, AVG(Salario) AS SalarioPromedio
FROM Nodo_Sierra.dbo.Vista_Global_Empleados
WHERE Salario >= 3750.00;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO

-- Crear indices no agrupados en Salario en ambos nodos
CREATE NONCLUSTERED INDEX IX_Sierra_Conf_Salario
    ON Nodo_Sierra.dbo.Empleados_Confidencial (Salario);

CREATE NONCLUSTERED INDEX IX_Costa_Conf_Salario
    ON Nodo_Costa.dbo.Empleados_Confidencial (Salario);
GO

-- Medicion DESPUES de crear indices
PRINT '=== MEDICION DESPUES DE INDICE ===';
SET STATISTICS IO ON;
SET STATISTICS TIME ON;

SELECT COUNT(*) AS EmpleadosAltoSalario, AVG(Salario) AS SalarioPromedio
FROM Nodo_Sierra.dbo.Vista_Global_Empleados
WHERE Salario >= 3750.00;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO

-- Limpieza de las filas sinteticas (se conservan los indices y los 7 empleados reales)
DELETE FROM Nodo_Sierra.dbo.Empleados_Confidencial WHERE ID >= 10000;
DELETE FROM Nodo_Sierra.dbo.Empleados_Operativa    WHERE ID >= 10000;
DELETE FROM Nodo_Costa.dbo.Empleados_Confidencial  WHERE ID >= 20000;
DELETE FROM Nodo_Costa.dbo.Empleados_Operativa     WHERE ID >= 20000;
GO

SELECT 'Estado final limpio (7 empleados)' AS Resumen, COUNT(*) AS TotalEmpleados
FROM Nodo_Sierra.dbo.Vista_Global_Empleados;
GO

-- ============================================================================
-- PRUEBAS PARA LAS REFLEXIONES
-- A) Que pasa con la replicacion sincrona si Nodo_Costa se cae (enlace roto)
-- B) Que pasa si Nodo_Costa responde lento (enlace lento)
-- C) Vista global generada desde un catalogo de nodos (crecer a N regiones)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- A) ENLACE CAIDO: Nodo_Costa fuera de linea mientras Sierra crea un departamento
-- ----------------------------------------------------------------------------
USE master;
GO
ALTER DATABASE Nodo_Costa SET OFFLINE WITH ROLLBACK IMMEDIATE;
GO

USE Nodo_Sierra;
GO
BEGIN TRY
    INSERT INTO dbo.Departamentos (DeptoID, NombreDepartamento)
    VALUES (5, 'Logistica');
END TRY
BEGIN CATCH
    SELECT 'Insert en Sierra con Costa caido' AS Prueba,
           ERROR_NUMBER()  AS CodigoError,
           ERROR_MESSAGE() AS MensajeError;
END CATCH;

-- El departamento 5 tampoco quedo en Sierra: el error del trigger revirtio todo
SELECT 'Depto 5 en Sierra' AS Verificacion, COUNT(*) AS Filas
FROM dbo.Departamentos WHERE DeptoID = 5;
GO

USE master;
GO
ALTER DATABASE Nodo_Costa SET ONLINE;
GO

-- ----------------------------------------------------------------------------
-- B) ENLACE LENTO: se simula que Nodo_Costa tarda 2 segundos en escribir
-- (trigger temporal en la tabla replica de Costa con WAITFOR DELAY)
-- ----------------------------------------------------------------------------
USE Nodo_Costa;
GO
CREATE OR ALTER TRIGGER dbo.tr_Simular_Red_Lenta
ON dbo.Departamentos
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    WAITFOR DELAY '00:00:02';
END;
GO

USE Nodo_Sierra;
GO
DECLARE @Inicio DATETIME2(3), @Fin DATETIME2(3);

-- Insert en una tabla local sin replicacion (referencia)
CREATE TABLE #SinReplica (DeptoID INT PRIMARY KEY, NombreDepartamento VARCHAR(100));
SET @Inicio = SYSDATETIME();
INSERT INTO #SinReplica VALUES (6, 'Compras');
SET @Fin = SYSDATETIME();
SELECT 'Insert local sin replica' AS Caso, DATEDIFF(MILLISECOND, @Inicio, @Fin) AS Milisegundos;

-- Insert en Departamentos de Sierra: el usuario espera a que Costa termine
SET @Inicio = SYSDATETIME();
INSERT INTO dbo.Departamentos (DeptoID, NombreDepartamento) VALUES (6, 'Compras');
SET @Fin = SYSDATETIME();
SELECT 'Insert en Sierra con Costa lento' AS Caso, DATEDIFF(MILLISECOND, @Inicio, @Fin) AS Milisegundos;

DROP TABLE #SinReplica;
GO

-- Se quita la simulacion y el departamento de prueba (el DELETE tambien se replica)
USE Nodo_Costa;
GO
DROP TRIGGER IF EXISTS dbo.tr_Simular_Red_Lenta;
GO
USE Nodo_Sierra;
GO
DELETE FROM dbo.Departamentos WHERE DeptoID = 6;

SELECT 'Sierra' AS Nodo, COUNT(*) AS Departamentos FROM Nodo_Sierra.dbo.Departamentos
UNION ALL
SELECT 'Costa', COUNT(*) FROM Nodo_Costa.dbo.Departamentos;
GO

-- ----------------------------------------------------------------------------
-- C) VISTA GLOBAL GENERADA DESDE UN CATALOGO DE NODOS
-- Con 50 regiones no se edita la vista a mano: se registra el nodo y un
-- procedimiento vuelve a armar el UNION ALL.
-- ----------------------------------------------------------------------------
USE Nodo_Sierra;
GO

IF OBJECT_ID('dbo.Nodos_Registrados', 'U') IS NOT NULL
    DROP TABLE dbo.Nodos_Registrados;
GO

CREATE TABLE dbo.Nodos_Registrados (
    NombreBD VARCHAR(50) NOT NULL PRIMARY KEY,
    Region   VARCHAR(20) NOT NULL UNIQUE,
    Activo   BIT         NOT NULL DEFAULT 1
);
GO

INSERT INTO dbo.Nodos_Registrados (NombreBD, Region) VALUES
    ('Nodo_Sierra', 'Sierra'),
    ('Nodo_Costa',  'Costa');
GO

CREATE OR ALTER PROCEDURE dbo.sp_Regenerar_Vista_Global
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.Nodos_Registrados WHERE Activo = 1)
        THROW 50001, 'No hay nodos activos registrados.', 1;

    DECLARE @Sql NVARCHAR(MAX);

    SELECT @Sql = STRING_AGG(CAST(
        N'SELECT O.ID, O.Nombre, O.Cedula, O.Region, C.Salario, C.HistorialMedico'
        + N' FROM ' + QUOTENAME(N.NombreBD) + N'.dbo.Empleados_Operativa AS O'
        + N' INNER JOIN ' + QUOTENAME(N.NombreBD) + N'.dbo.Empleados_Confidencial AS C'
        + N' ON O.ID = C.ID' AS NVARCHAR(MAX)),
        NCHAR(13) + NCHAR(10) + N'UNION ALL' + NCHAR(13) + NCHAR(10))
        WITHIN GROUP (ORDER BY N.NombreBD)
    FROM dbo.Nodos_Registrados AS N
    WHERE N.Activo = 1;

    SET @Sql = N'CREATE OR ALTER VIEW dbo.Vista_Global_Empleados AS' + NCHAR(13) + NCHAR(10) + @Sql;
    EXEC sys.sp_executesql @Sql;

    SELECT COUNT(*) AS NodosEnLaVista
    FROM dbo.Nodos_Registrados WHERE Activo = 1;
END;
GO

-- Nueva region de prueba: Nodo_Oriente, con la misma estructura fragmentada
USE master;
GO
IF DB_ID('Nodo_Oriente') IS NOT NULL
BEGIN
    ALTER DATABASE Nodo_Oriente SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE Nodo_Oriente;
END
GO
CREATE DATABASE Nodo_Oriente;
GO
USE Nodo_Oriente;
GO
CREATE TABLE dbo.Empleados_Operativa (
    ID      INT          NOT NULL PRIMARY KEY,
    Nombre  VARCHAR(100) NOT NULL,
    Cedula  VARCHAR(10)  NOT NULL UNIQUE,
    Region  VARCHAR(20)  NOT NULL CONSTRAINT CK_Oriente_Region CHECK (Region = 'Oriente')
);
CREATE TABLE dbo.Empleados_Confidencial (
    ID              INT            NOT NULL PRIMARY KEY,
    Salario         DECIMAL(10, 2) NOT NULL CONSTRAINT CK_Oriente_Salario CHECK (Salario > 0),
    HistorialMedico VARCHAR(250)   NOT NULL,
    CONSTRAINT FK_Oriente_Conf_Op FOREIGN KEY (ID) REFERENCES dbo.Empleados_Operativa(ID)
);
GO
INSERT INTO dbo.Empleados_Operativa (ID, Nombre, Cedula, Region)
VALUES (301, 'Rosa Grefa', '1501234567', 'Oriente');
INSERT INTO dbo.Empleados_Confidencial (ID, Salario, HistorialMedico)
VALUES (301, 1900.00, 'Vacunas de fiebre amarilla al dia');
GO

-- Registrar el nodo y regenerar: la vista crece sin escribir otro UNION ALL a mano
USE Nodo_Sierra;
GO
INSERT INTO dbo.Nodos_Registrados (NombreBD, Region) VALUES ('Nodo_Oriente', 'Oriente');
EXEC dbo.sp_Regenerar_Vista_Global;

SELECT Region, COUNT(*) AS Empleados
FROM dbo.Vista_Global_Empleados
GROUP BY Region
ORDER BY Region;
GO

-- Regreso al estado de la tarea (2 regiones) y se borra el nodo de prueba
DELETE FROM dbo.Nodos_Registrados WHERE NombreBD = 'Nodo_Oriente';
EXEC dbo.sp_Regenerar_Vista_Global;
GO
USE master;
GO
ALTER DATABASE Nodo_Oriente SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
DROP DATABASE Nodo_Oriente;
GO

SELECT 'Estado final' AS Resumen, COUNT(*) AS TotalEmpleados
FROM Nodo_Sierra.dbo.Vista_Global_Empleados;
GO
