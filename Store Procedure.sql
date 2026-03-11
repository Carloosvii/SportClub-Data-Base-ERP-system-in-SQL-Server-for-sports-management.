-----------------------------------------------------
--------- STORE PROCEDURE
-----------------------------------------------------

-- 1.-Registrar compra de una actividad con cuota

USE [ClubDeportivo]

CREATE OR ALTER PROCEDURE OPERACION.spRegistrarCompraActividadCuota
    @ID_Usuario INT,
    @ID_Horario INT,
    @MetodoPago VARCHAR(20),
    @Banco VARCHAR(50) = NULL,
    @NumTarjeta VARCHAR(20) = NULL,
    @VigMes INT = NULL,
    @VigAnio INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
        -- Validar que el horario existe y es una actividad con cuota
        IF NOT EXISTS (
            SELECT 1
            FROM OPERACION.HORARIO H
            JOIN OPERACION.SERVICIOS_ACTIVIDADES SA ON H.ID_SERVICIO_ACTIVIDAD = SA.ID_SERVICIO_ACTIVIDAD
            JOIN OPERACION.CUOTA C ON SA.ID_SERVICIO_ACTIVIDAD = C.ID_SERVICIO_ACTIVIDAD
            WHERE H.ID_HORARIO = @ID_Horario
        )
        BEGIN
            RAISERROR('El horario no corresponde a una actividad con cuota.', 16, 1);
            RETURN;
        END
        
        DECLARE @Costo DECIMAL(10,2),
                @ID_Insc INT;

        SELECT @Costo = C.COSTO
        FROM OPERACION.HORARIO H
        JOIN OPERACION.CUOTA C ON H.ID_SERVICIO_ACTIVIDAD = C.ID_SERVICIO_ACTIVIDAD
        WHERE H.ID_HORARIO = @ID_Horario;

        -- Registrar inscripción como PAGADA
        INSERT INTO OPERACION.INSCRIPCION(ID_USUARIO, ID_HORARIO, ESTADO_INSCRIPCION)
        VALUES(@ID_Usuario, @ID_Horario, 'PAGADA');

        SET @ID_Insc = SCOPE_IDENTITY();

        -- Registrar pago
        INSERT INTO OPERACION.PAGOS(
            ID_USUARIO, ID_INSCRIPCION, MONTO,
            METODO_PAGO, BANCO, NUM_TARJETA, VIGENCIA_MES, VIGENCIA_ANIO, TIPO_CONCEPTO
        )
        VALUES(
            @ID_Usuario, @ID_Insc, @Costo,
            @MetodoPago, @Banco, @NumTarjeta, @VigMes, @VigAnio, 'ACTIVIDAD'
        );

        PRINT 'Compra registrada correctamente.';
    END TRY
    BEGIN CATCH
        PRINT ERROR_MESSAGE();
    END CATCH
END;
GO

---------------------
-- sección de prueba 1
---------------------

SELECT H.ID_HORARIO, SA.NOMBRE_ACTIVIDAD, C.COSTO
FROM OPERACION.HORARIO H
JOIN OPERACION.SERVICIOS_ACTIVIDADES SA ON H.ID_SERVICIO_ACTIVIDAD = SA.ID_SERVICIO_ACTIVIDAD
JOIN OPERACION.CUOTA C ON SA.ID_SERVICIO_ACTIVIDAD = C.ID_SERVICIO_ACTIVIDAD;

EXEC OPERACION.spRegistrarCompraActividadCuota
    @ID_Usuario = 1,
    @ID_Horario = 3,   -- un horario con cuota
    @MetodoPago = 'Tarjeta',
    @Banco = 'BBVA',
    @NumTarjeta = '4111111111111111',
    @VigMes = 12,
    @VigAnio = 2028;

SELECT * FROM OPERACION.INSCRIPCION ORDER BY ID_INSCRIPCION DESC;
SELECT * FROM OPERACION.PAGOS ORDER BY ID_PAGO DESC;

---------------------------------------------------------------
--2.- SP registrar reservación de actividad SIN cuota (gratuita)
----------------------------------------------------------------
CREATE OR ALTER PROCEDURE OPERACION.spRegistrarActividadGratuita
    @ID_Usuario INT,
    @ID_Horario INT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
        IF NOT EXISTS(
            SELECT 1 
            FROM OPERACION.HORARIO H
            JOIN OPERACION.SERVICIOS_ACTIVIDADES SA ON H.ID_SERVICIO_ACTIVIDAD = SA.ID_SERVICIO_ACTIVIDAD
            WHERE H.ID_HORARIO = @ID_Horario
              AND SA.TIPO_ACTIVIDAD = 'GRATUITA'
        )
        BEGIN
            RAISERROR('La actividad indicada no es gratuita.', 16, 1);
            RETURN;
        END

        INSERT INTO OPERACION.INSCRIPCION(ID_USUARIO, ID_HORARIO, ESTADO_INSCRIPCION)
        VALUES(@ID_Usuario, @ID_Horario, 'SOLICITADA');

        PRINT 'Inscripción registrada (actividad gratuita).';

    END TRY
    BEGIN CATCH
        PRINT ERROR_MESSAGE();
    END CATCH
END;
GO
-----------------------
-- sección de prueba 2
-----------------------
SELECT H.ID_HORARIO, SA.NOMBRE_ACTIVIDAD
FROM OPERACION.HORARIO H
JOIN OPERACION.SERVICIOS_ACTIVIDADES SA ON H.ID_SERVICIO_ACTIVIDAD = SA.ID_SERVICIO_ACTIVIDAD
WHERE SA.TIPO_ACTIVIDAD = 'GRATUITA';

EXEC OPERACION.spRegistrarActividadGratuita 
    @ID_Usuario = 1,
    @ID_Horario = 5; 

SELECT * FROM OPERACION.INSCRIPCION ORDER BY ID_INSCRIPCION DESC;

--------------------------------------
-- 3.- SP registrar dieta de un socio
--------------------------------------
CREATE OR ALTER PROCEDURE OPERACION.spRegistrarDieta
    @ID_Usuario INT,
    @ID_Platillo INT,
    @DiaSemana VARCHAR(15),
    @CaloriasTotales INT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
        IF NOT EXISTS(SELECT 1 FROM MEMBRESIA.SOCIO WHERE ID_USUARIO=@ID_Usuario)
        BEGIN
            RAISERROR('El usuario no es socio.', 16, 1);
            RETURN;
        END

        INSERT INTO OPERACION.DIETA(ID_USUARIO, ID_PLATILLO, DIA_SEMANA, CALORIAS_TOTALES)
        VALUES (@ID_Usuario, @ID_Platillo, @DiaSemana, @CaloriasTotales);

        PRINT 'Dieta registrada correctamente.';
    END TRY
    BEGIN CATCH
        PRINT ERROR_MESSAGE();
    END CATCH
END;
GO
----------------------------------
-- 3.- sección de pruebas
----------------------------------

SELECT * FROM OPERACION.PLATILLO;

EXEC OPERACION.spRegistrarDieta
    @ID_Usuario = 1,
    @ID_Platillo = 2,
    @DiaSemana = 'Lunes',
    @CaloriasTotales = 550;

SELECT * FROM OPERACION.DIETA ORDER BY ID_DIETA DESC;

-----------------------------------------------------
-- 4.- SP registrar entrenamiento de un socio
----------------------------------------------------

CREATE OR ALTER PROCEDURE OPERACION.spRegistrarEntrenamiento
    @ID_Usuario INT,
    @DiaSemana VARCHAR(15),
    @HoraInicio TIME,
    @DuracionMinutos INT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY

        IF NOT EXISTS(SELECT 1 FROM MEMBRESIA.SOCIO WHERE ID_USUARIO=@ID_Usuario)
        BEGIN
            RAISERROR('El usuario no es socio.', 16, 1);
            RETURN;
        END

        INSERT INTO OPERACION.ENTRENAMIENTO(ID_USUARIO, DIA_SEMANA, HORA_INICIO, DURACION_MINUTOS)
        VALUES(@ID_Usuario, @DiaSemana, @HoraInicio, @DuracionMinutos);

        PRINT 'Entrenamiento registrado.';
    END TRY
    BEGIN CATCH
        PRINT ERROR_MESSAGE();
    END CATCH
END;
GO

--------------------
-- 4.- sección de pruebas
---------------------------

EXEC OPERACION.spRegistrarEntrenamiento
    @ID_Usuario = 1,
    @DiaSemana = 'Martes',
    @HoraInicio = '07:00',
    @DuracionMinutos = 60;

	SELECT * FROM OPERACION.ENTRENAMIENTO ORDER BY ID_ENTRENAMIENTO DESC;

--------------------------------------------------
-- 5.- SP registrar actividades/servicios del club
---------------------------------------------------
CREATE OR ALTER PROCEDURE OPERACION.spRegistrarActividad
    @Nombre VARCHAR(100),
    @Descripcion VARCHAR(MAX),
    @Tipo VARCHAR(20),
    @EdadMin INT = 16
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
        INSERT INTO OPERACION.SERVICIOS_ACTIVIDADES(NOMBRE_ACTIVIDAD, DESCRIPCION, TIPO_ACTIVIDAD, EDAD_MINIMA)
        VALUES(@Nombre, @Descripcion, @Tipo, @EdadMin);

        PRINT 'Actividad del club registrada.';

    END TRY
    BEGIN CATCH
        PRINT ERROR_MESSAGE();
    END CATCH
END;
GO

-------------------------------
-- 5.- sección de pruebas
-------------------------------
EXEC OPERACION.spRegistrarActividad
    @Nombre = 'Yoga Terapéutico',
    @Descripcion = 'Sesiones suaves y guiadas para recuperación física',
    @Tipo = 'GRATUITA',
    @EdadMin = 18;

	SELECT * FROM OPERACION.SERVICIOS_ACTIVIDADES ORDER BY ID_SERVICIO_ACTIVIDAD DESC;

-----------------------------------------------------------
-- 6.- SP búsqueda de socios por nombre / paterno / materno
-----------------------------------------------------------

CREATE OR ALTER PROCEDURE MEMBRESIA.spBuscarSocios
    @Nombre VARCHAR(50) = NULL,
    @Paterno VARCHAR(50) = NULL,
    @Materno VARCHAR(50) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT 
        U.ID_USUARIO,
        U.NOMBRE,
        U.APELLIDO_P,
        U.APELLIDO_M,
        S.NUM_SOCIO,
        S.TIPO_MEMBRESIA,
        S.ESTADO_SOCIO
    FROM MEMBRESIA.USUARIO_WEB U
    JOIN MEMBRESIA.SOCIO S ON U.ID_USUARIO = S.ID_USUARIO
    WHERE
        (@Nombre IS NULL OR U.NOMBRE LIKE '%' + @Nombre + '%')
        AND (@Paterno IS NULL OR U.APELLIDO_P LIKE '%' + @Paterno + '%')
        AND (@Materno IS NULL OR U.APELLIDO_M LIKE '%' + @Materno + '%');
END;
GO

------------------------------------
-- 6.- sección  de pruebas 
------------------------------------
Select * from MEMBRESIA.USUARIO_WEB

EXEC MEMBRESIA.spBuscarSocios @Nombre = 'Javier';

EXEC MEMBRESIA.spBuscarSocios @Paterno = 'Navarro';

EXEC MEMBRESIA.spBuscarSocios @Paterno = 'Roman', @Materno = 'Luz';


EXEC MEMBRESIA.spBuscarSocios 
    @Nombre = 'Ricardo', 
    @Paterno = 'Campos', 
    @Materno = 'Vega';
