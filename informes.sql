/*
   ARCHIVO: informes.sql
   AUTOR: Equipo Club Deportivo
   FECHA: 28/Nov/2025
   DESCRIPCION: Script DML AVANZADO para Informes.
*/

USE [ClubDeportivo]
GO


-- VISTA 1: Malla de Horarios Completa 
-- Muestra todas las clases, horarios y profesores de forma legible.
GO
CREATE OR ALTER VIEW OPERACION.VI_Malla_Horarios_Completa
AS
SELECT 
    SA.NOMBRE_ACTIVIDAD,
    H.DIA_SEMANA,
    -- Formateamos la hora pa que se vea bonita
    FORMAT(CAST(H.HORA_INICIO AS DATETIME), 'HH:mm') + ' - ' + FORMAT(CAST(H.HORA_FIN AS DATETIME), 'HH:mm') AS HORARIO,
    I.NOMBRE_INSTALACION AS LUGAR,
    U.NOMBRE + ' ' + U.APELLIDO_P AS PROFESOR
FROM 
    OPERACION.HORARIO H
JOIN OPERACION.SERVICIOS_ACTIVIDADES SA ON H.ID_SERVICIO_ACTIVIDAD = SA.ID_SERVICIO_ACTIVIDAD
JOIN OPERACION.INSTALACION I ON H.ID_INSTALACION = I.ID_INSTALACION
JOIN MEMBRESIA.EMPLEADO E ON H.ID_PROFESOR = E.ID_USUARIO
JOIN MEMBRESIA.USUARIO_WEB U ON E.ID_USUARIO = U.ID_USUARIO;
GO

-- VISTA 2: Ranking de Socios por Gasto
-- Calcula cuánto ha gastado cada socio en total histórico.
GO
CREATE OR ALTER VIEW MEMBRESIA.VI_Ranking_Socios_Gasto
AS
SELECT 
    S.ID_USUARIO,
    S.NUM_SOCIO,
    U.NOMBRE + ' ' + U.APELLIDO_P AS NOMBRE_SOCIO,
    COUNT(I.ID_INSCRIPCION) AS ACTIVIDADES_COMPRADAS,
    ISNULL(SUM(P.MONTO), 0) AS TOTAL_GASTADO
FROM 
    MEMBRESIA.SOCIO S
JOIN MEMBRESIA.USUARIO_WEB U ON S.ID_USUARIO = U.ID_USUARIO
LEFT JOIN OPERACION.INSCRIPCION I ON S.ID_USUARIO = I.ID_USUARIO
LEFT JOIN OPERACION.PAGOS P ON I.ID_INSCRIPCION = P.ID_INSCRIPCION
GROUP BY 
    S.ID_USUARIO, S.NUM_SOCIO, U.NOMBRE, U.APELLIDO_P;
GO

select * from OPERACION.SERVICIOS_ACTIVIDADES

-- VISTA 3: Datos de Cumpleaños
-- Prepara la lista de cumpleaños con correos.
GO
CREATE OR ALTER VIEW MEMBRESIA.VI_Socios_Cumpleanios
AS
SELECT 
    S.NUM_SOCIO,
    U.NOMBRE + ' ' + U.APELLIDO_P AS NOMBRE_COMPLETO,
    S.FECHA_NACIMIENTO,
    MONTH(S.FECHA_NACIMIENTO) AS MES_CUMPLE,
    DAY(S.FECHA_NACIMIENTO) AS DIA_CUMPLE,
    (SELECT TOP 1 CORREO FROM MEMBRESIA.SOCIO_CORREO WHERE ID_USUARIO = S.ID_USUARIO) AS EMAIL
FROM 
    MEMBRESIA.SOCIO S
JOIN MEMBRESIA.USUARIO_WEB U ON S.ID_USUARIO = U.ID_USUARIO;
GO




-- FUNCION 1: Obtener Accesos por Rango de Fechas 
-- Recibe fechas y devuelve una tabla con los datos filtrados.
GO
CREATE OR ALTER FUNCTION OPERACION.fn_ObtenerAccesosPorFechas
(
    @FechaInicio DATE,
    @FechaFin DATE
)
RETURNS TABLE
AS
RETURN
(
    SELECT 
        S.NUM_SOCIO,
        U.NOMBRE + ' ' + U.APELLIDO_P AS NOMBRE_COMPLETO,
        A.FECHA AS DIA,
        A.HORA_INICIO AS HORA_ENTRADA,
        A.HORA_FIN AS HORA_SALIDA,
        I.NOMBRE_INSTALACION
    FROM 
        OPERACION.ALQUILER A
    JOIN MEMBRESIA.SOCIO S ON A.ID_USUARIO = S.ID_USUARIO
    JOIN MEMBRESIA.USUARIO_WEB U ON S.ID_USUARIO = U.ID_USUARIO
    JOIN OPERACION.INSTALACION I ON A.ID_INSTALACION = I.ID_INSTALACION
    WHERE 
        A.FECHA BETWEEN @FechaInicio AND @FechaFin
        AND A.ESTADO_ALQUILER IN ('ENTREGADO', 'DEVUELTO')
);
GO

-- FUNCION 2: Calcular Ingresos Totales de una Actividad en un Mes
-- Recibe una actividad y fecha, devuelve el dinero recaudado (DECIMAL).
GO
CREATE OR ALTER FUNCTION OPERACION.fn_CalcularIngresosActividad
(
    @IdActividad INT,
    @Mes INT,
    @Anio INT
)
RETURNS DECIMAL(10,2)
AS
BEGIN
    DECLARE @Total DECIMAL(10,2);

    SELECT @Total = SUM(P.MONTO)
    FROM OPERACION.PAGOS P
    JOIN OPERACION.INSCRIPCION I ON P.ID_INSCRIPCION = I.ID_INSCRIPCION
    JOIN OPERACION.HORARIO H ON I.ID_HORARIO = H.ID_HORARIO
    WHERE H.ID_SERVICIO_ACTIVIDAD = @IdActividad
      AND MONTH(P.FECHA_PAGO) = @Mes
      AND YEAR(P.FECHA_PAGO) = @Anio;

    RETURN ISNULL(@Total, 0);
END;
GO




-- REPORTE 1: Listado de ingresos diarios
-- USO: SELECT * FROM OPERACION.fn_ObtenerAccesosPorFechas(...)
GO
CREATE OR ALTER PROCEDURE pa_ReporteIngresosDiarios
    @FechaInicio DATE,
    @FechaFin DATE
AS
BEGIN
    -- Llamamos a la FUNCIÓN 1
    SELECT * FROM OPERACION.fn_ObtenerAccesosPorFechas(@FechaInicio, @FechaFin)
    ORDER BY DIA DESC, HORA_ENTRADA ASC;
END;
GO

-- REPORTE 2: Rating Top 5 Actividades (Mes)
GO
CREATE OR ALTER PROCEDURE pa_Top5ActividadesDelMes
    @Mes INT,
    @Anio INT
AS
BEGIN
    SELECT TOP 5
        SA.NOMBRE_ACTIVIDAD,
        COUNT(I.ID_INSCRIPCION) AS TOTAL_SOLICITUDES
    FROM OPERACION.INSCRIPCION I
    JOIN OPERACION.HORARIO H ON I.ID_HORARIO = H.ID_HORARIO
    JOIN OPERACION.SERVICIOS_ACTIVIDADES SA ON H.ID_SERVICIO_ACTIVIDAD = SA.ID_SERVICIO_ACTIVIDAD
    WHERE MONTH(I.FECHA_INSCRIPCION) = @Mes AND YEAR(I.FECHA_INSCRIPCION) = @Anio
    GROUP BY SA.NOMBRE_ACTIVIDAD
    ORDER BY TOTAL_SOLICITUDES DESC;
END;
GO

-- REPORTE 3: Top 5 Actividades Vendidas (Rango)
GO
CREATE OR ALTER PROCEDURE pa_Top5ActividadesPorRango
    @FechaInicio DATETIME,
    @FechaFin DATETIME
AS
BEGIN
    SELECT TOP 5
        SA.NOMBRE_ACTIVIDAD,
        COUNT(I.ID_INSCRIPCION) AS VENTAS,
        SUM(P.MONTO) AS INGRESOS
    FROM OPERACION.INSCRIPCION I
    JOIN OPERACION.HORARIO H ON I.ID_HORARIO = H.ID_HORARIO
    JOIN OPERACION.SERVICIOS_ACTIVIDADES SA ON H.ID_SERVICIO_ACTIVIDAD = SA.ID_SERVICIO_ACTIVIDAD
    JOIN OPERACION.PAGOS P ON I.ID_INSCRIPCION = P.ID_INSCRIPCION
    WHERE I.FECHA_INSCRIPCION BETWEEN @FechaInicio AND @FechaFin
    GROUP BY SA.NOMBRE_ACTIVIDAD
    ORDER BY VENTAS DESC;
END;
GO

-- REPORTE 4: Los 30 mejores socios
-- USO: Consultamos la VISTA 2
GO
CREATE OR ALTER PROCEDURE pa_Top30MejoresSocios
AS
BEGIN
    SELECT TOP 30 * FROM MEMBRESIA.VI_Ranking_Socios_Gasto
    WHERE TOTAL_GASTADO > 0
    ORDER BY ACTIVIDADES_COMPRADAS DESC, TOTAL_GASTADO DESC;
END;
GO

-- REPORTE 5: Las 5 actividades menos solicitadas
go
CREATE OR ALTER PROCEDURE pa_Top15ActividadesMenosSolicitadas
AS
BEGIN
    SELECT TOP 15 
        SA.NOMBRE_ACTIVIDAD,
        COUNT(I.ID_INSCRIPCION) AS TOTAL_INSCRIPCIONES,
        ISNULL(C.COSTO, 0) AS COSTO -- Se toma de la tabla CUOTA
    FROM 
        OPERACION.SERVICIOS_ACTIVIDADES SA
    LEFT JOIN OPERACION.CUOTA C ON SA.ID_SERVICIO_ACTIVIDAD = C.ID_SERVICIO_ACTIVIDAD
    LEFT JOIN OPERACION.HORARIO H ON SA.ID_SERVICIO_ACTIVIDAD = H.ID_SERVICIO_ACTIVIDAD
    LEFT JOIN OPERACION.INSCRIPCION I ON H.ID_HORARIO = I.ID_HORARIO
    GROUP BY SA.NOMBRE_ACTIVIDAD, C.COSTO
    ORDER BY TOTAL_INSCRIPCIONES ASC;
END;
GO

-- REPORTE 6: Cumpleaños del mes
-- USO: Consultamos la VISTA 3 y filtramos
GO
CREATE OR ALTER PROCEDURE pa_ReporteCumpleaniosDelMes
AS
BEGIN
    DECLARE @MesActual INT = MONTH(GETDATE());
    
    SELECT NOMBRE_COMPLETO, FECHA_NACIMIENTO, EMAIL 
    FROM MEMBRESIA.VI_Socios_Cumpleanios
    WHERE MES_CUMPLE = @MesActual
    ORDER BY DIA_CUMPLE;
END;
GO

-- REPORTE 7: Listado de actividades y horarios
-- USO: Consultamos la VISTA 1 directamente
GO
CREATE OR ALTER PROCEDURE pa_ReporteMallaHorarios
AS
BEGIN
    SELECT * FROM OPERACION.VI_Malla_Horarios_Completa
    ORDER BY 
        CASE DIA_SEMANA 
            WHEN 'Lunes' THEN 1 WHEN 'Martes' THEN 2 WHEN 'Miercoles' THEN 3 
            WHEN 'Jueves' THEN 4 WHEN 'Viernes' THEN 5 WHEN 'Sabado' THEN 6 WHEN 'Domingo' THEN 7 
        END;
END;
GO

-- REPORTE 8: Reporte mensual actividades cuota
-- USO: Usamos la FUNCIÓN 2 para calcular el monto
GO
CREATE OR ALTER PROCEDURE pa_ReporteIngresosPorActividad
    @Mes INT,
    @Anio INT
AS
BEGIN
    SELECT 
        SA.NOMBRE_ACTIVIDAD,
        -- Llamada a la Función Escalar
        OPERACION.fn_CalcularIngresosActividad(SA.ID_SERVICIO_ACTIVIDAD, @Mes, @Anio) AS MONTO_RECAUDADO
    FROM OPERACION.SERVICIOS_ACTIVIDADES SA
    WHERE SA.TIPO_ACTIVIDAD = 'CUOTA'
    ORDER BY MONTO_RECAUDADO DESC;
END;
GO

-- REPORTE 9: Nuevos ingresos de socios
GO
CREATE OR ALTER PROCEDURE pa_ReporteNuevosSocios
    @Mes INT,
    @Anio INT
AS
BEGIN
    SELECT 
        U.NOMBRE + ' ' + U.APELLIDO_P AS SOCIO,
        S.TIPO_MEMBRESIA,
        S.FECHA_SOCIO
    FROM MEMBRESIA.SOCIO S
    JOIN MEMBRESIA.USUARIO_WEB U ON S.ID_USUARIO = U.ID_USUARIO
    WHERE MONTH(S.FECHA_SOCIO) = @Mes AND YEAR(S.FECHA_SOCIO) = @Anio;
END;
GO

-- REPORTE 10: Reporte mensual de pagos
GO
CREATE OR ALTER PROCEDURE pa_ReportePagosMensual
    @Mes INT,
    @Anio INT
AS
BEGIN
    SELECT 
        DAY(P.FECHA_PAGO) AS DIA,
        U.NOMBRE + ' ' + U.APELLIDO_P AS SOCIO,
        P.MONTO,
        P.TIPO_CONCEPTO
    FROM OPERACION.PAGOS P
    JOIN MEMBRESIA.SOCIO S ON P.ID_USUARIO = S.ID_USUARIO
    JOIN MEMBRESIA.USUARIO_WEB U ON S.ID_USUARIO = U.ID_USUARIO
    WHERE MONTH(P.FECHA_PAGO) = @Mes AND YEAR(P.FECHA_PAGO) = @Anio
    ORDER BY DIA;
END;
GO


----PRUEBAS----

-- Muestra quién entró al club en un rango de fechas.
-- Usamos del 1 al 30 de Noviembre 2025
EXEC pa_ReporteIngresosDiarios '2025-11-01', '2025-11-30';



-- Muestra las actividades con más inscripciones en Noviembre (Mes 11) de 2025
EXEC pa_Top5ActividadesDelMes @Mes = 11, @Anio = 2025;



-- Similar al anterior pero suma dinero y permite fechas específicas
EXEC pa_Top5ActividadesPorRango '2025-11-01', '2025-11-30';


-- Ranking de socios que más gastan y más actividades compran.
EXEC pa_Top30MejoresSocios;


-- Muestra las actividades con menos inscripciones
EXEC pa_Top15ActividadesMenosSolicitadas;


-- Muestra quién cumple años este mes (Nota: Si ejecutamos esto hoy, 
-- mostrará los del mes actual de tu sistema. Si no hay datos de cumple
-- para tu mes actual en la carga inicial, podría salir vacío).
EXEC pa_ReporteCumpleaniosDelMes;



-- Listado completo de clases, días, horas y quién las da.
EXEC pa_ReporteMallaHorarios;



-- Cuánto dinero dejó cada clase de paga (Tenis, Box, etc.) en Noviembre 2025
EXEC pa_ReporteIngresosPorActividad @Mes = 11, @Anio = 2025;



-- Socios que se dieron de alta en Noviembre 2025
EXEC pa_ReporteNuevosSocios @Mes = 11, @Anio = 2025;



-- Desglose de cada pago recibido día por día en Noviembre 2025
EXEC pa_ReportePagosMensual @Mes = 11, @Anio = 2025;





 SELECT 
    S.NUM_SOCIO,
    U.NOMBRE + ' ' + U.APELLIDO_P AS NOMBRE_COMPLETO,
    SA.NOMBRE_ACTIVIDAD,
    SA.TIPO_ACTIVIDAD, -- 'C'=Cuota, 'G'=Gratis, 'CU'=Cultural
    P.FECHA_PAGO,
    P.METODO_PAGO,
    P.MONTO AS IMPORTE_PAGADO
FROM 
    MEMBRESIA.SOCIO S
JOIN 
    MEMBRESIA.USUARIO_WEB U ON S.ID_USUARIO = U.ID_USUARIO
JOIN 
    OPERACION.INSCRIPCION I ON S.ID_USUARIO = I.ID_USUARIO
JOIN 
    OPERACION.HORARIO H ON I.ID_HORARIO = H.ID_HORARIO
JOIN 
    OPERACION.SERVICIOS_ACTIVIDADES SA ON H.ID_SERVICIO_ACTIVIDAD = SA.ID_SERVICIO_ACTIVIDAD
LEFT JOIN 
    OPERACION.PAGOS P ON I.ID_INSCRIPCION = P.ID_INSCRIPCION
WHERE 
    S.NUM_SOCIO = 1007; --- le cambiamos el num del socio
GO