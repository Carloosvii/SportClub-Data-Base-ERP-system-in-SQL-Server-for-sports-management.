/*
   ARCHIVO: seguridad.sql
   AUTOR: Equipo Club Deportivo
   FECHA: 28/Nov/2025
   DESCRIPCION: Script DCL para la gestión de seguridad.
                - Implementa los 2 Roles del PDF: SOCIO y EMPLEADO.
                - Procedimiento para crear usuarios y asignarles su rol.
*/

USE [ClubDeportivo]
GO


-- =================================================================================
-- ROL EMPLEADO: "Se encarga del control y gestión del club"
-- =================================================================================

CREATE ROLE ROL_EMPLEADO;
GO

CREATE ROLE ROL_SOCIO;
GO

-- =================================================================================
-- 2. ASIGNACIÓN DE PERMISOS (GRANT)
-- =================================================================================

-- --- PERMISOS PARA EMPLEADO ---
-- El empleado necesita acceso total para gestionar el negocio.
GRANT CONTROL ON SCHEMA::MEMBRESIA TO ROL_EMPLEADO;
GRANT CONTROL ON SCHEMA::OPERACION TO ROL_EMPLEADO;


-- --- PERMISOS PARA SOCIO ---
-- El socio NO debe poder borrar tablas ni ver sueldos de empleados.

-- 1. Puede VER catálogos (Para saber qué clases hay, horarios, etc.)
GRANT SELECT ON OPERACION.SERVICIOS_ACTIVIDADES TO ROL_SOCIO;
GRANT SELECT ON OPERACION.HORARIO TO ROL_SOCIO;
GRANT SELECT ON OPERACION.INSTALACION TO ROL_SOCIO;
GRANT SELECT ON OPERACION.PLATILLO TO ROL_SOCIO;
GRANT SELECT ON OPERACION.EJERCICIO TO ROL_SOCIO;

-- 2. Puede REGISTRAR operaciones (Inscribirse, Reservar, Pagar)
-- Se le da permiso de INSERT y SELECT en tablas transaccionales
GRANT SELECT, INSERT ON OPERACION.INSCRIPCION TO ROL_SOCIO;
GRANT SELECT, INSERT ON OPERACION.ALQUILER TO ROL_SOCIO;
GRANT SELECT, INSERT ON OPERACION.PAGOS TO ROL_SOCIO;

-- 3. Puede VER sus propios datos (y de su familia)
GRANT SELECT ON MEMBRESIA.SOCIO TO ROL_SOCIO;
GRANT SELECT ON MEMBRESIA.SOCIO_FAMILIAR TO ROL_SOCIO;

GO

-- =================================================================================
-- 3. PROCEDIMIENTO ALMACENADO PARA ALTA DE USUARIOS
-- =================================================================================

CREATE OR ALTER PROCEDURE pa_AltaUsuarioSeguridad
    @UsuarioLogin VARCHAR(50),
    @Contrasena VARCHAR(50),
    @TipoUsuario VARCHAR(10) -- Se espera 'SOCIO' o 'EMPLEADO'
AS
BEGIN
    SET NOCOUNT ON;
    
    DECLARE @SQL_CreateLogin NVARCHAR(MAX);
    DECLARE @SQL_CreateUser NVARCHAR(MAX);
    DECLARE @SQL_AddRole NVARCHAR(MAX);

    BEGIN TRY
        -- 1. Crear el LOGIN en el servidor (Nivel Instancia)
        IF NOT EXISTS (SELECT name FROM master.sys.server_principals WHERE name = @UsuarioLogin)
        BEGIN
            SET @SQL_CreateLogin = 'CREATE LOGIN ' + QUOTENAME(@UsuarioLogin) + 
                                   ' WITH PASSWORD = ''' + @Contrasena + ''', ' +
                                   ' DEFAULT_DATABASE = [ClubDeportivo], CHECK_EXPIRATION = OFF, CHECK_POLICY = OFF';
            EXEC sp_executesql @SQL_CreateLogin;
            PRINT 'Login de servidor creado: ' + @UsuarioLogin;
        END

        -- 2. Crear el USUARIO en la base de datos (Nivel BD)
        IF NOT EXISTS (SELECT name FROM sys.database_principals WHERE name = @UsuarioLogin)
        BEGIN
            SET @SQL_CreateUser = 'CREATE USER ' + QUOTENAME(@UsuarioLogin) + ' FOR LOGIN ' + QUOTENAME(@UsuarioLogin);
            EXEC sp_executesql @SQL_CreateUser;
            PRINT 'Usuario de base de datos creado: ' + @UsuarioLogin;
        END

        -- 3. Asignar el ROL según si es SOCIO o EMPLEADO
        IF @TipoUsuario = 'EMPLEADO'
        BEGIN
            SET @SQL_AddRole = 'ALTER ROLE ROL_EMPLEADO ADD MEMBER ' + QUOTENAME(@UsuarioLogin);
            EXEC sp_executesql @SQL_AddRole;
            PRINT '-> Asignado a ROL_EMPLEADO';
        END
        ELSE IF @TipoUsuario = 'SOCIO'
        BEGIN
            SET @SQL_AddRole = 'ALTER ROLE ROL_SOCIO ADD MEMBER ' + QUOTENAME(@UsuarioLogin);
            EXEC sp_executesql @SQL_AddRole;
            PRINT '-> Asignado a ROL_SOCIO';
        END
        ELSE
        BEGIN
            PRINT 'ERROR: Tipo de usuario no válido. Use "SOCIO" o "EMPLEADO".';
        END

    END TRY
    BEGIN CATCH
        PRINT 'ERROR CRÍTICO: ' + ERROR_MESSAGE();
    END CATCH
END;
GO






-----PROBAMOS PA VER SI JALA

-- Creamos un Empleado
-- Parametros: Usuario, Contraseña, Rol ('EMP')
EXEC pa_AltaUsuarioSeguridad 'test_empleado', 'admin123', 'EMPLEADO';

-- Creamos un Socio
-- Parametros: Usuario, Contraseña, Rol ('SOCIO')
EXEC pa_AltaUsuarioSeguridad 'test_socio', 'user123', 'SOCIO';
GO


-- Cambiamos el contexto de ejecución para actuar como el empleado
EXECUTE AS USER = 'test_empleado';

    -- El empleado tiene permiso SELECT en esquema MEMBRESIA, so deberia funcionar
    SELECT ID_USUARIO, NUM_SOCIO, ESTADO_SOCIO 
    FROM MEMBRESIA.SOCIO 
    WHERE ESTADO_SOCIO = 'A';
    
    -- El empleado tiene permiso UPDATE en esquema OPERACION, debe de funcionar
    UPDATE OPERACION.CUOTA 
    SET COSTO = 600.00 
    WHERE ID_SERVICIO_ACTIVIDAD = 2; -- ID del Tenis
    
    IF @@ROWCOUNT > 0

-- Regresamos a ser Administrador/Dueño
REVERT;
GO


-- Cambiamos el contexto para actuar como el socio
EXECUTE AS USER = 'test_socio';

    -- El socio tiene GRANT SELECT en tablas de catálogos, debe de funcionar
    SELECT TOP 5 * FROM OPERACION.HORARIO;

    BEGIN TRY
        -- El socio NO tiene permiso DELETE, debe de fallar
        DELETE FROM OPERACION.PAGOS WHERE ID_PAGO = 1;
    END TRY
    BEGIN CATCH
        PRINT '      Error: ' + ERROR_MESSAGE();
    END CATCH
    

    BEGIN TRY
        -- El socio NO tiene acceso a la tabla EMPLEADO, debe de fallar
        UPDATE MEMBRESIA.EMPLEADO SET SUELDO = 50000 WHERE ID_USUARIO = 1;
    END TRY
    BEGIN CATCH
        PRINT '      Error: ' + ERROR_MESSAGE();
    END CATCH

REVERT;
GO