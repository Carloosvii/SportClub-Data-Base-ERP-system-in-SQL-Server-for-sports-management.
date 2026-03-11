# 🏟️ SportClub Management System - SQL Server

Este proyecto presenta el diseño y la implementación de una base de datos integral para la gestión de un **Club Deportivo**. El sistema automatiza desde la matrícula de socios hasta la planificación personalizada de entrenamientos y dietas.

## 🚀 Características Principales
* **Gestión de Socios:** Control de membresías (VIP/Estándar), métodos de pago y validación de adeudos.
* **Reservaciones:** Control de instalaciones (canchas, albercas, gimnasios) y materiales en franjas horarias.
* **Salud y Bienestar:** Módulos para asignación de dietas basadas en calorías y rutinas de ejercicio diarias.
* **Business Intelligence:** Procedimientos almacenados para generar reportes de ingresos, ratings de actividades y desempeño de socios.

## 🛠️ Stack Tecnológico
* **Motor:** SQL Server (T-SQL)
* **Modelado:** ER-Studio / DIA
* **Documentación:** Word (incluido en el repositorio)

## 📂 Estructura del Proyecto
* `/creaBase.sql`: DDL para la creación de tablas, llaves y restricciones.
* `/dml.sql`: Procedimientos almacenados, funciones y vistas.
* `/seguridad.sql`: Configuración de usuarios y permisos (DCL).
* `/informes.sql`: Scripts para la generación de los 10 reportes estadísticos solicitados.
* `/validaTriggers.sql`: Pruebas automatizadas de lógica de negocio.
* `/cargaInicial.sql`: Datos de prueba (20 socios, 10 empleados, etc.).

## 📊 Diseño de la Base de Datos
Aquí puedes ver el Modelo Relacional:
![Modelo Relacional](./6Equipo-ClubDeportivo (1).jpeg)

---
**Proyecto Final - Ingeniería de Bases de Datos**
