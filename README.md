# 📦 Proactive Inventory Alerts & Analytics Engine (Oracle EBS R12)

¡Bienvenido al núcleo técnico del **Motor Proactivo de Alertas de Almacén y Analítica de Inventario**! Este repositorio contiene una solución empresarial robusta y de alta disponibilidad desarrollada en PL/SQL Avanzado para **Oracle E-Business Suite (R12)**. Su función principal es interceptar, clasificar y distribuir de forma automatizada métricas críticas asociadas al control de lotes caducados o próximos a vencer en la cadena de suministro (SCM). 

El sistema opera bajo una arquitectura dual: alimenta simultáneamente herramientas analíticas modernas (`Power BI`, `Oracle Discoverer`) mediante vistas optimizadas de indexación masiva, y actúa de manera proactiva disparando reportes consolidados en formato HTML nativo directo a los buzones de los responsables de cada planta logística mediante Sockets SMTP (`UTL_SMTP`).

Para garantizar estándares de diseño de nivel Senior, la solución elimina por completo dependencias de formatos propietarios rígidos (como los archivos binarios `.rdf` de Oracle Reports), abstrayendo la lógica en componentes desacoplados de alto rendimiento y **tolerantes a fallos por desbordamiento de memoria corporativa**.

---

## 📂 Estructura del Repositorio

El proyecto está estructurado de manera modular, aislando la capa analítica de datos de la capa de orquestación transaccional y mensajería:

### 📊 1. Capa de Datos y Analytics (`database/views`)
* **`xxinv_expiry_lots_v.sql`**: Vista unificada de alto rendimiento que cruza el maestro de artículos, saldos disponibles y el control de lotes transaccional (`MTL_LOT_NUMBERS`, `MTL_ONHAND_QUANTITIES_DETAIL`, `MTL_SYSTEM_ITEMS_B`). Calcula dinámicamente los umbrales de vida útil en días y segmenta de forma atómica los estados de stock. Está diseñada específicamente para admitir consultas concurrentes masivas desde herramientas como Power BI sin penalizar el rendimiento transaccional del ERP.

### ⚙️ 2. Motores de Automatización y Mensajería (`database/packages`)
* **`xxcm_email_util_pkg.pks` / `.pkb`**: API utilitaria corporativa reutilizable cross-module para el empaquetado y despacho de correos bajo estándar MIME. Soluciona las limitaciones clásicas de longitud en cadenas de texto implementando flujos de escritura segmentados basados en **`CLOB`**, aislando la complejidad técnica del protocolo de red de bajo nivel.
* **`xxinv_lot_expiry_pkg.pks` / `.pkb`**: Orquestador principal del proceso concurrente programado. Agrupa los lotes críticos mediante colecciones indexadas en memoria RAM asociadas a cada organización física de inventario (plantas de manufactura/distribución). Aplica el patrón *DRY (Don't Repeat Yourself)* abstrayendo el renderizado dinámico de filas HTML con alertas por código de colores, mitigando fugas de recursos mediante el vaciado estructurado de variables temporales.

---

## ⚙️ Especificaciones del Entorno de Validación
Para asegurar la compatibilidad nativa con arquitecturas de bases de datos empresariales, el motor se ha validado bajo el siguiente entorno técnico:
* **Entorno ERP:** Oracle Applications E-Business Suite R12 (Esquema centralizador `APPS`).
* **Motor de Base de Datos:** Oracle Database 11g / 12c (Soporte completo de PL/SQL Avanzado).
* **Capa de Comunicaciones:** Protocolo SMTP de red corporativa mediante los paquetes nativos `UTL_SMTP` y `UTL_TCP`.
* **Automatización:** Registrable de forma nativa como un Programa Concurrente (`FND_CONCURRENT`) ejecutable mediante planificaciones horarias/diarias automáticas.

---

## ⚠️ Buenas Prácticas y Resiliencia en Producción
* **Tolerancia a Fallos de Memoria (Eliminación de `ORA-06502`):** En entornos reales con picos masivos de inventario obsoleto, el uso de variables tradicionales `VARCHAR2(32000)` provoca caídas críticas del sistema al superar el límite de 32KB en la construcción de tablas HTML. Este motor ha sido rediseñado utilizando punteros dinámicos **`CLOB`** inicializados con `DBMS_LOB.createtemporary`, asegurando escalabilidad ilimitada ante cualquier volumen de datos.
* **Abstracción Estricta de Infraestructura (Sanitización):** Se han purgado del código fuente todas las referencias directas a dominios web productivos, direcciones IP físicas de servidores de correo internos (`smart-host`), nomenclaturas de esquemas propietarios y correos electrónicos reales de personal de planta, sustituyéndose por parámetros genéricos y configuraciones estándar de la industria (`@enterprise.com`).