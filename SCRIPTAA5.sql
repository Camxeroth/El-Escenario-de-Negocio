
-- fase de nodos
USE master;
GO

-- borra los nodos si ya existen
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

CREATE DATABASE Nodo_Sierra;
GO
CREATE DATABASE Nodo_Costa;
GO

--  comprobar que existen los nodos
SELECT name AS Nodo, create_date AS FechaCreacion
FROM sys.databases
WHERE name IN ('Nodo_Sierra', 'Nodo_Costa');
GO


/* ============================================================================
   fase 2: esquema y fragmentacion
   cada nodo guarda los empleados de su region.
   los datos operativos y confidenciales van separados.
   los rangos de id evitan duplicados entre nodos.
   ============================================================================ */

---- nodo sierra  
USE Nodo_Sierra;
GO

CREATE TABLE dbo.Empleados_Operativo (
    ID      INT          NOT NULL,
    Nombre  VARCHAR(100) NOT NULL,
    Cedula  CHAR(10)     NOT NULL,
    Region  VARCHAR(10)  NOT NULL,
    CONSTRAINT PK_EmpOperativo_Sierra PRIMARY KEY (ID),
    CONSTRAINT UQ_EmpOperativo_Cedula_Sierra UNIQUE (Cedula),
    CONSTRAINT CK_Region_Sierra CHECK (Region = 'Sierra'),     -- limita el nodo a sierra
    CONSTRAINT CK_ID_Sierra CHECK (ID BETWEEN 1 AND 999)
);
GO

CREATE TABLE dbo.Empleados_Confidencial (
    ID              INT           NOT NULL,
    Salario         DECIMAL(10,2) NOT NULL,
    HistorialMedico VARCHAR(500)  NULL,
    CONSTRAINT PK_EmpConfidencial_Sierra PRIMARY KEY (ID),
    CONSTRAINT FK_EmpConf_EmpOp_Sierra FOREIGN KEY (ID) REFERENCES dbo.Empleados_Operativo (ID),
    CONSTRAINT CK_Salario_Sierra CHECK (Salario > 0)            -- el salario debe ser positivo
);
GO

INSERT INTO dbo.Empleados_Operativo (ID, Nombre, Cedula, Region) VALUES
 (1, 'Carlos Andrade',  '0601234567', 'Sierra'),
 (2, 'Maria Guaman',    '0602345678', 'Sierra'),
 (3, 'Luis Paredes',    '1703456789', 'Sierra');

INSERT INTO dbo.Empleados_Confidencial (ID, Salario, HistorialMedico) VALUES
 (1, 1200.00, 'Hipertension controlada'),
 (2, 1500.50, 'Sin antecedentes'),
 (3,  980.00, 'Alergia a penicilina');
GO

--   revisar datos de sierra
SELECT * FROM Nodo_Sierra.dbo.Empleados_Operativo;
SELECT * FROM Nodo_Sierra.dbo.Empleados_Confidencial;
GO

---  nodo costa  
USE Nodo_Costa;
GO

CREATE TABLE dbo.Empleados_Operativo (
    ID      INT          NOT NULL,
    Nombre  VARCHAR(100) NOT NULL,
    Cedula  CHAR(10)     NOT NULL,
    Region  VARCHAR(10)  NOT NULL,
    CONSTRAINT PK_EmpOperativo_Costa PRIMARY KEY (ID),
    CONSTRAINT UQ_EmpOperativo_Cedula_Costa UNIQUE (Cedula),
    CONSTRAINT CK_Region_Costa CHECK (Region = 'Costa'),
    CONSTRAINT CK_ID_Costa CHECK (ID BETWEEN 1000 AND 1999)
);
GO

CREATE TABLE dbo.Empleados_Confidencial (
    ID              INT           NOT NULL,
    Salario         DECIMAL(10,2) NOT NULL,
    HistorialMedico VARCHAR(500)  NULL,
    CONSTRAINT PK_EmpConfidencial_Costa PRIMARY KEY (ID),
    CONSTRAINT FK_EmpConf_EmpOp_Costa FOREIGN KEY (ID) REFERENCES dbo.Empleados_Operativo (ID),
    CONSTRAINT CK_Salario_Costa CHECK (Salario > 0)
);
GO

INSERT INTO dbo.Empleados_Operativo (ID, Nombre, Cedula, Region) VALUES
 (1000, 'Ana Zambrano',   '0901234567', 'Costa'),
 (1001, 'Jorge Macias',   '0902345678', 'Costa'),
 (1002, 'Sofia Villamar', '0903456789', 'Costa');

INSERT INTO dbo.Empleados_Confidencial (ID, Salario, HistorialMedico) VALUES
 (1000, 1300.00, 'Asma leve'),
 (1001, 1100.75, 'Sin antecedentes'),
 (1002, 1750.00, 'Diabetes tipo 2');
GO

--  revisar datos de costa
SELECT * FROM Nodo_Costa.dbo.Empleados_Operativo;
SELECT * FROM Nodo_Costa.dbo.Empleados_Confidencial;
GO

-- probar region incorrecta
BEGIN TRY
    INSERT INTO Nodo_Costa.dbo.Empleados_Operativo (ID, Nombre, Cedula, Region)
    VALUES (1500, 'Empleado Mal Ubicado', '0999999999', 'Sierra');
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS Numero, ERROR_MESSAGE() AS Mensaje;
END CATCH
GO

-- unir las tablas de cada nodo
SELECT o.ID, o.Nombre, o.Cedula, o.Region, c.Salario, c.HistorialMedico
FROM Nodo_Sierra.dbo.Empleados_Operativo o
JOIN Nodo_Sierra.dbo.Empleados_Confidencial c ON c.ID = o.ID;

SELECT o.ID, o.Nombre, o.Cedula, o.Region, c.Salario, c.HistorialMedico
FROM Nodo_Costa.dbo.Empleados_Operativo o
JOIN Nodo_Costa.dbo.Empleados_Confidencial c ON c.ID = o.ID;
GO


/* ============================================================================
   fase 3.1: vista global en sierra
   une las tablas y junta los dos nodos.
   ============================================================================ */
USE Nodo_Sierra;
GO

CREATE OR ALTER VIEW dbo.Vista_Global_Empleados
AS
    SELECT o.ID, o.Nombre, o.Cedula, o.Region, c.Salario, c.HistorialMedico
    FROM Nodo_Sierra.dbo.Empleados_Operativo  o
    JOIN Nodo_Sierra.dbo.Empleados_Confidencial c ON c.ID = o.ID
    UNION ALL
    SELECT o.ID, o.Nombre, o.Cedula, o.Region, c.Salario, c.HistorialMedico
    FROM Nodo_Costa.dbo.Empleados_Operativo  o
    JOIN Nodo_Costa.dbo.Empleados_Confidencial c ON c.ID = o.ID;
GO

--  consultar la vista global
SELECT * FROM Nodo_Sierra.dbo.Vista_Global_Empleados;
GO


/* ============================================================================
   fase 3.2: catalogo de departamentos en los dos nodos
   cada nodo guarda una copia completa.
   el id se copia tal cual.
   ============================================================================ */
USE Nodo_Costa;
GO
CREATE TABLE dbo.Departamentos (
    DeptoID            INT          NOT NULL PRIMARY KEY,
    NombreDepartamento VARCHAR(100) NOT NULL
);
GO

USE Nodo_Sierra;
GO
CREATE TABLE dbo.Departamentos (
    DeptoID            INT          NOT NULL PRIMARY KEY,
    NombreDepartamento VARCHAR(100) NOT NULL
);
GO

-- replica los cambios de sierra a costa
-- todo va en la misma transaccion
-- borra las claves viejas y agrega las nuevas
CREATE OR ALTER TRIGGER dbo.trg_Replica_Departamentos
ON dbo.Departamentos
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;   -- si falla costa, se revierte sierra

    DELETE FROM Nodo_Costa.dbo.Departamentos
    WHERE DeptoID IN (SELECT DeptoID FROM deleted);

    INSERT INTO Nodo_Costa.dbo.Departamentos (DeptoID, NombreDepartamento)
    SELECT DeptoID, NombreDepartamento FROM inserted;
END
GO

--  probar insert
INSERT INTO Nodo_Sierra.dbo.Departamentos (DeptoID, NombreDepartamento) VALUES
 (1, 'Recursos Humanos'),
 (2, 'Tecnologia'),
 (3, 'Finanzas');
SELECT 'SIERRA' AS Nodo, * FROM Nodo_Sierra.dbo.Departamentos;
SELECT 'COSTA'  AS Nodo, * FROM Nodo_Costa.dbo.Departamentos;
GO

-- probar update
UPDATE Nodo_Sierra.dbo.Departamentos SET NombreDepartamento = 'Tecnologia e Innovacion' WHERE DeptoID = 2;
SELECT 'SIERRA' AS Nodo, * FROM Nodo_Sierra.dbo.Departamentos;
SELECT 'COSTA'  AS Nodo, * FROM Nodo_Costa.dbo.Departamentos;
GO

-- probar delete
DELETE FROM Nodo_Sierra.dbo.Departamentos WHERE DeptoID = 3;
SELECT 'SIERRA' AS Nodo, * FROM Nodo_Sierra.dbo.Departamentos;
SELECT 'COSTA'  AS Nodo, * FROM Nodo_Costa.dbo.Departamentos;
GO


/* ============================================================================
   pruebas de replicacion sincrona
   experimento a: nodo caido
   ejecutar paso a paso.
   ============================================================================ */

-- a1. dejar costa fuera de linea
USE master;
GO
ALTER DATABASE Nodo_Costa SET OFFLINE WITH ROLLBACK IMMEDIATE;
GO

-- a2. intentar insertar con costa fuera de linea
USE Nodo_Sierra;
GO
INSERT INTO dbo.Departamentos (DeptoID, NombreDepartamento) VALUES (10, 'Logistica');
GO

-- a3. comprobar que se revirtio en sierra
SELECT * FROM Nodo_Sierra.dbo.Departamentos WHERE DeptoID = 10;   -- deben salir 0 filas
GO

-- a4. volver a poner costa en linea
USE master;
GO
ALTER DATABASE Nodo_Costa SET ONLINE;
GO

/* ----------------------------------------------------------------------------
   experimento b: enlace lento o bloqueo.
   hacen falta dos ventanas de consulta.
   ventana 2: ejecutar y dejar abierta sin commit

       use nodo_costa;
       begin transaction;
       select * from dbo.departamentos with (tablockx, holdlock);
       -- dejar abierta: simula un nodo lento

   ventana 1: ejecutar lo siguiente.
   espera 5 segundos y falla por lock_timeout. cap 12

       use nodo_sierra;
       set lock_timeout 5000;
       insert into dbo.departamentos (deptoid, nombredepartamento) values (11, 'legal');
       -- error 1222: se agoto la espera del bloqueo

   ventana 2: ejecutar rollback transaction para liberar el bloqueo.
   ventana 1: restablecer lock_timeout y revisar:
       select * from nodo_sierra.dbo.departamentos where deptoid = 11;  -- 0 filas
   ---------------------------------------------------------------------------- */


/* ============================================================================
   fase 4: simular 2pc en costa
   primero insertan las dos tablas.
   si todo sale bien, se confirma; si falla algo, se revierte.
   ============================================================================ */
USE Nodo_Costa;
GO

CREATE OR ALTER PROCEDURE dbo.sp_ContratarEmpleado_Costa
    @ID              INT,
    @Nombre          VARCHAR(100),
    @Cedula          CHAR(10),
    @Salario         DECIMAL(10,2),
    @HistorialMedico VARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @VotoOperativo    VARCHAR(20) = 'SIN RESPUESTA';
    DECLARE @VotoConfidencial VARCHAR(20) = 'SIN RESPUESTA';
    DECLARE @FilasVisibles    INT;

    BEGIN TRY
        BEGIN TRANSACTION;                                   -- inicia la transaccion

        PRINT '=== FASE 1: PREPARACION (ID ' + CAST(@ID AS VARCHAR(10)) + ') ===';

        -- participante 1: tabla operativa
        INSERT INTO Nodo_Costa.dbo.Empleados_Operativo (ID, Nombre, Cedula, Region)
        VALUES (@ID, @Nombre, @Cedula, 'Costa');
        SET @VotoOperativo = 'LISTO';
        PRINT 'Participante 1 (Operativa)    : ' + @VotoOperativo;

        -- participante 2: tabla confidencial
        INSERT INTO Nodo_Costa.dbo.Empleados_Confidencial (ID, Salario, HistorialMedico)
        VALUES (@ID, @Salario, @HistorialMedico);
        SET @VotoConfidencial = 'LISTO';
        PRINT 'Participante 2 (Confidencial) : ' + @VotoConfidencial;

        PRINT '=== FASE 2: DECISION -> GLOBAL COMMIT ===';
        COMMIT TRANSACTION;
        PRINT 'Resultado: empleado registrado correctamente.';
    END TRY
    BEGIN CATCH
        PRINT '=== FASE 1: ALGUN PARTICIPANTE VOTO ABORTAR ===';
        PRINT 'Participante 1 (Operativa)    : ' + CASE WHEN @VotoOperativo = 'LISTO' THEN 'LISTO' ELSE 'ABORTAR (fallo)' END;
        PRINT 'Participante 2 (Confidencial) : ' + CASE WHEN @VotoConfidencial = 'LISTO' THEN 'LISTO'
                                                         WHEN @VotoOperativo = 'LISTO' THEN 'ABORTAR (fallo)'
                                                         ELSE 'NO EJECUTADO' END;
        PRINT 'Error ' + CAST(ERROR_NUMBER() AS VARCHAR(10)) + ': ' + ERROR_MESSAGE();

        IF XACT_STATE() <> 0
        BEGIN
            -- revisar el dato parcial antes de revertir
            SELECT @FilasVisibles = COUNT(*) FROM Nodo_Costa.dbo.Empleados_Operativo WHERE ID = @ID;
            PRINT 'Filas operativas del ID ' + CAST(@ID AS VARCHAR(10)) + ' visibles ANTES del rollback: ' + CAST(@FilasVisibles AS VARCHAR(10));

            PRINT '=== FASE 2: DECISION -> GLOBAL ABORT (ROLLBACK) ===';
            ROLLBACK TRANSACTION;
        END

        SELECT @FilasVisibles = COUNT(*) FROM Nodo_Costa.dbo.Empleados_Operativo WHERE ID = @ID;
        PRINT 'Filas operativas del ID ' + CAST(@ID AS VARCHAR(10)) + ' DESPUES del rollback: ' + CAST(@FilasVisibles AS VARCHAR(10));
    END CATCH
END
GO

--  caso correcto, commit
EXEC Nodo_Costa.dbo.sp_ContratarEmpleado_Costa
     @ID = 1010, @Nombre = 'Pedro Intriago', @Cedula = '0904567890',
     @Salario = 950.00, @HistorialMedico = 'Sin antecedentes';
GO
SELECT o.*, c.Salario, c.HistorialMedico
FROM Nodo_Costa.dbo.Empleados_Operativo o
JOIN Nodo_Costa.dbo.Empleados_Confidencial c ON c.ID = o.ID
WHERE o.ID = 1010;                                               -- cap 14: 1 fila
GO

-- cap 15: falla por salario negativo y hace rollback
-- la insercion operativa ocurre primero, pero se revierte
EXEC Nodo_Costa.dbo.sp_ContratarEmpleado_Costa
     @ID = 1011, @Nombre = 'Lucia Cedeno', @Cedula = '0905678901',
     @Salario = -500.00, @HistorialMedico = 'Sin antecedentes';
GO
SELECT 'Operativa'    AS Tabla, COUNT(*) AS Filas FROM Nodo_Costa.dbo.Empleados_Operativo    WHERE ID = 1011
UNION ALL
SELECT 'Confidencial' AS Tabla, COUNT(*) AS Filas FROM Nodo_Costa.dbo.Empleados_Confidencial WHERE ID = 1011;
GO                                                               -- cap 16: ambas quedan en 0

--  falla por id duplicado
EXEC Nodo_Costa.dbo.sp_ContratarEmpleado_Costa
     @ID = 1010, @Nombre = 'Duplicado Prueba', @Cedula = '0906789012',
     @Salario = 800.00, @HistorialMedico = NULL;
GO

--  revisar consistencia

SELECT o.ID AS Huerfano_Operativo
FROM Nodo_Costa.dbo.Empleados_Operativo o
LEFT JOIN Nodo_Costa.dbo.Empleados_Confidencial c ON c.ID = o.ID
WHERE c.ID IS NULL;                                              -- 0 filas

--  revisar la vista global
SELECT * FROM Nodo_Sierra.dbo.Vista_Global_Empleados ORDER BY ID;
GO