


-- =================================================================================
---TRIGGERS 
-- =================================================================================


USE [ClubDeportivo]
GO

-- TRIGGER 1: Validar Deuda
-- Regla: "Si el socio debe más de un mes ya no puede ingresar a las instalaciones"
CREATE OR ALTER TRIGGER OPERACION.TRG_Validar_Deuda
ON OPERACION.INSCRIPCION
AFTER INSERT
AS
BEGIN
    DECLARE @IdUsuario INT;  
    DECLARE @Estado CHAR(1);
    SELECT @IdUsuario = i.ID_USUARIO FROM inserted i;
    
    -- Verifica estado en tabla SOCIO
    SELECT @Estado = ESTADO_SOCIO FROM MEMBRESIA.SOCIO WHERE ID_USUARIO = @IdUsuario;

    IF @Estado = 'A' -- A = Adeudo
    BEGIN
        RAISERROR ('ACCESO DENEGADO: El socio presenta adeudos pendientes.', 16, 1);
        ROLLBACK TRANSACTION;
    END
END;
GO

-- TRIGGER 2: Límite de Entrenamiento
-- Regla: "Hasta 2 horas de entrenamiento al día"
CREATE OR ALTER TRIGGER OPERACION.TRG_Limite_Entrenamiento
ON OPERACION.ENTRENAMIENTO
AFTER INSERT, UPDATE
AS
BEGIN
    DECLARE @IdUsuario INT;
    DECLARE @DiaSemana VARCHAR(15);
    DECLARE @TotalMinutos INT;

    -- 1. Obtenemos quién es y qué día se está intentando registrar
    SELECT @IdUsuario = i.ID_USUARIO, @DiaSemana = i.DIA_SEMANA 
    FROM inserted i;

    -- 2. Sumamos SOLO los entrenamientos de ESE USUARIO en ESE DÍA ESPECÍFICO
    SELECT @TotalMinutos = SUM(DURACION_MINUTOS) 
    FROM OPERACION.ENTRENAMIENTO 
    WHERE ID_USUARIO = @IdUsuario AND DIA_SEMANA = @DiaSemana;

    -- 3. Validamos si ese día se pasó de 120 minutos (2 horas)
    IF @TotalMinutos > 120 
    BEGIN
        RAISERROR ('ERROR: El socio excede las 2 horas de entrenamiento permitidas para el día %s.', 16, 1, @DiaSemana);
        ROLLBACK TRANSACTION;
    END
END;
GO

-- TRIGGER 3: Duración de Reserva
-- Regla: Las reservaciones serán de una hora
CREATE OR ALTER TRIGGER OPERACION.TRG_Duracion_Reserva
ON OPERACION.ALQUILER
AFTER INSERT, UPDATE
AS
BEGIN
    DECLARE @Inicio TIME;
    DECLARE @Fin TIME;
    SELECT @Inicio = HORA_INICIO, @Fin = HORA_FIN FROM inserted;
    
    -- Valida que la diferencia sea exactamente 60 minutos
    IF DATEDIFF(MINUTE, @Inicio, @Fin) <> 60
    BEGIN
        RAISERROR ('REGLA: La reservación debe durar exactamente 1 hora.', 16, 1);
        ROLLBACK TRANSACTION;
    END
END;
GO



--- TRIGGER 4: Ser un socio registrado es condición indispensable para adquirir servicios de cuota e ingresar al club 

CREATE OR ALTER TRIGGER OPERACION.TRG_Validar_Acceso_Instalaciones
ON OPERACION.ALQUILER
AFTER INSERT
AS
BEGIN
    DECLARE @IdUsuario INT;
    DECLARE @Estado CHAR(1);
    DECLARE @ExisteSocio BIT;

    SELECT @IdUsuario = i.ID_USUARIO FROM inserted i;
    
    -- 1. Validar que sea Socio Registrado
    IF NOT EXISTS (SELECT 1 FROM MEMBRESIA.SOCIO WHERE ID_USUARIO = @IdUsuario)
    BEGIN
        RAISERROR ('ERROR DE ACCESO: El usuario no es un socio registrado activo.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- 2. Validar que el Socio tenga derecho a ingresar que no tenga adeudos
    SELECT @Estado = ESTADO_SOCIO FROM MEMBRESIA.SOCIO WHERE ID_USUARIO = @IdUsuario;

    IF @Estado = 'A' -- A = Adeudo
    BEGIN
        RAISERROR ('ACCESO DENEGADO: El socio presenta adeudos y no puede utilizar las instalaciones.', 16, 1);
        ROLLBACK TRANSACTION;
    END
END;
GO




IF OBJECT_ID('OPERACION.trg_Validar_Pagos_Insert','TR') IS NOT NULL
    DROP TRIGGER OPERACION.trg_Validar_Pagos_Insert;
GO

CREATE TRIGGER OPERACION.trg_Validar_Pagos_Insert
ON OPERACION.PAGOS
INSTEAD OF INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- 1) Socios inexistentes en inserted
    IF EXISTS (
        SELECT 1
        FROM inserted i
        LEFT JOIN MEMBRESIA.SOCIO s ON i.ID_USUARIO = s.ID_USUARIO
        WHERE i.ID_USUARIO IS NOT NULL AND s.ID_USUARIO IS NULL
    )
    BEGIN
        RAISERROR('INSERT FALLIDO: algún ID_USUARIO de los insertados no existe en MEMBRESIA.SOCIO.',16,1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- 2) Fecha dentro de los primeros 5 días (si FECHA_PAGO=NULL se usará DEFAULT en INSERT real; aquí verificamos sólo los que traen fecha)
    IF EXISTS (
        SELECT 1
        FROM inserted i
        WHERE i.FECHA_PAGO IS NOT NULL AND DAY(i.FECHA_PAGO) > 5
    )
    BEGIN
        RAISERROR('INSERT FALLIDO: los pagos sólo se permiten del día 1 al 5 de cada mes.',16,1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- 3) Tipo concepto permitido (ajusta lista según tus reglas)
    IF EXISTS (
        SELECT 1
        FROM inserted i
        WHERE i.TIPO_CONCEPTO IS NOT NULL
          AND i.TIPO_CONCEPTO NOT IN ('INSCRIPCION','TRIMESTRE','MENSUAL','BONO','OTRO')
    )
    BEGIN
        RAISERROR('INSERT FALLIDO: TIPO_CONCEPTO inválido en alguno de los registros.',16,1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- 4) Si todo bien, insertar las filas (respetando DEFAULTs)
    INSERT INTO OPERACION.PAGOS (
        ID_USUARIO, ID_INSCRIPCION, MONTO, FECHA_PAGO, METODO_PAGO, BANCO,
        NUM_TARJETA, VIGENCIA_MES, VIGENCIA_ANIO, TIPO_CONCEPTO
    )
    SELECT
        ID_USUARIO, ID_INSCRIPCION, MONTO,
        COALESCE(FECHA_PAGO, CONVERT(date, GETDATE())),
        METODO_PAGO, BANCO, NUM_TARJETA, VIGENCIA_MES, VIGENCIA_ANIO, TIPO_CONCEPTO
    FROM inserted;

END;
GO
select * from MEMBRESIA.SOCIO
INSERT INTO OPERACION.PAGOS (ID_USUARIO, MONTO, TIPO_CONCEPTO, FECHA_PAGO)
VALUES 
(1, 400, 'MENSUAL', '2025-03-02'),
(1, 450, 'MENSUAL', '2025-03-04'); 


-- Asumimos que el bono se registra en una tabla de BONOS o en la misma de PAGOS.
--Aquí te dejo un trigger que detecta cada socio que cumple un múltiplo de 5 años desde su FECHA_REGISTRO.
CREATE TRIGGER TR_Bono_Antiguedad
ON MEMBRESIA.SOCIO
AFTER UPDATE
AS
BEGIN
    DECLARE @id INT, @fecha DATE, @anios INT;

    SELECT @id = ID_USUARIO, @fecha = FECHA_SOCIO
    FROM inserted;

    SET @anios = DATEDIFF(YEAR, @fecha, GETDATE());

    IF (@anios % 5 = 0 AND @anios > 0)
    BEGIN
        INSERT INTO OPERACION.BONOS (ID_USUARIO, FECHA_BONO, MONTO)
        VALUES (@id, GETDATE(), 500);  -- ejemplo: bono de $500
    END
END;
GO

UPDATE MEMBRESIA.SOCIO
SET FECHA_SOCIO = '2020-03-01'
WHERE ID_USUARIO = 21;

UPDATE MEMBRESIA.SOCIO
SET NUM_SOCIO = NUM_SOCIO -- cualquier campo para disparar
WHERE ID_USUARIO = 21;

SELECT * FROM OPERACION.PAGOS WHERE ID_USUARIO = 21;

-- Los socios deben pagar su cuota cada 3 meses.
-- El trigger revisará cada pago y verificará que no pasen más de 3 meses desde el último

CREATE TRIGGER TR_Cuota_Trimestral
ON OPERACION.PAGOS
FOR INSERT
AS
BEGIN
    DECLARE @id INT, @ultimoPago DATE, @nuevoPago DATE;

    SELECT @id = ID_USUARIO, @nuevoPago = FECHA_PAGO
    FROM inserted;

    SELECT @ultimoPago = MAX(FECHA_PAGO)
    FROM OPERACION.PAGOS
    WHERE ID_USUARIO = @id
      AND ID_PAGO NOT IN (SELECT ID_PAGO FROM inserted);

    IF (@ultimoPago IS NOT NULL AND DATEDIFF(MONTH, @ultimoPago, @nuevoPago) > 3)
    BEGIN
        RAISERROR('El socio debe pagar una cuota cada 3 meses como máximo.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

/* Periodo de inscripciones
Supongamos que las inscripciones solo son válidas en un periodo, por ejemplo:
del 1 al 15 de cada mes (esto es lo que suele pedir el profe).
Lo ajusto a tus reglas si me dices otra fecha*/

CREATE TRIGGER TR_Periodo_Inscripciones
ON OPERACION.INSCRIPCION
FOR INSERT
AS
BEGIN
    DECLARE @fecha DATE;

    SELECT @fecha = FECHA_INSCRIPCION
    FROM inserted;

    IF (DAY(@fecha) NOT BETWEEN 1 AND 15)
    BEGIN
        RAISERROR('Las inscripciones solo son válidas del día 1 al 15 de cada mes.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO
