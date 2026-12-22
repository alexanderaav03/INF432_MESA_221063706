--01_crear_base.sql · Base de la ficha personal,
--esquemas por capa y tablas de control 

USE master;
GO
IF DB_ID('INF432_MESA_221063706') IS NOT NULL
BEGIN
    ALTER DATABASE INF432_MESA_221063706 SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE INF432_MESA_221063706;
END
GO
CREATE DATABASE INF432_MESA_221063706;
GO
USE INF432_MESA_221063706;
GO
CREATE SCHEMA stage;    -- aterrizaje: copia temporal de lo que llega del ERP
GO
CREATE SCHEMA bronze;   -- capa Bronce: datos crudos, sin cambios
GO
CREATE SCHEMA silver;   -- capa Plata: datos limpios y tipados
GO
CREATE SCHEMA gold;     -- capa Oro: constelación para análisis
GO
CREATE SCHEMA control;  -- control de las cargas
GO

-- Una fila por cada carga (inicial o incremental)
CREATE TABLE control.carga (
    id_carga INT IDENTITY(1,1) PRIMARY KEY,
    codigo_examen  VARCHAR(20) NOT NULL DEFAULT 'MESA-221063706',
    tipo VARCHAR(12)  NOT NULL,   -- INICIAL / INCREMENTAL
    inicio  DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    fin  DATETIME2  NULL,
    estado VARCHAR(10)  NOT NULL DEFAULT 'EN CURSO', -- EN CURSO / OK / ERROR
    mensaje NVARCHAR(4000) NULL
);

-- Marca de agua por tabla del ERP: hasta qué fecha de modificación ya se extrajo
CREATE TABLE control.marca_agua (
    tabla_origen VARCHAR(60) PRIMARY KEY,
    ultima_marca DATETIME2   NOT NULL,
    actualizado  DATETIME2   NOT NULL DEFAULT SYSDATETIME()
);

-- Bitácora: filas leídas e insertadas por etapa y tabla (cifras de control)
CREATE TABLE control.bitacora (
    id  INT IDENTITY(1,1) PRIMARY KEY,
    id_carga  INT NOT NULL REFERENCES control.carga(id_carga),
    etapa   VARCHAR(20)  NOT NULL,   -- EXTRACCION / BRONCE / PLATA / ORO
    tabla   VARCHAR(60)  NOT NULL,
    filas_leidas  INT NULL,
    filas_insertadas INT NULL,
    filas_rechazadas INT NOT NULL DEFAULT 0,
    momento DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    estado  VARCHAR(10)  NOT NULL DEFAULT 'OK',
    mensaje NVARCHAR(4000) NULL
);

-- Filas que Plata no acepta: duplicados eliminados e inválidas rechazadas, con su motivo
CREATE TABLE control.rechazo (
    id INT IDENTITY(1,1) PRIMARY KEY,
    id_carga INT NOT NULL REFERENCES control.carga(id_carga),
    tabla VARCHAR(60)  NOT NULL,
    clave_origen  VARCHAR(100)  NOT NULL,
    tipo VARCHAR(12)   NOT NULL,     -- DUPLICADO / INVALIDO
    motivo NVARCHAR(400) NOT NULL,
    momento  DATETIME2   NOT NULL DEFAULT SYSDATETIME()
);
GO