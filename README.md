# El Escenario de Negocio: simulación de una base de datos distribuida en SQL Server

## Descripción

Este proyecto académico simula una base de datos distribuida para la gestión de empleados en dos regiones de Ecuador: Sierra y Costa. Cada nodo se representa mediante una base de datos independiente (`Nodo_Sierra` y `Nodo_Costa`) dentro de una misma instancia de SQL Server.

El script permite estudiar la fragmentación de datos, la transparencia de acceso, la replicación síncrona, el manejo de fallos y la atomicidad de las transacciones.

## Objetivos

- Implementar fragmentación horizontal por región y vertical por tipo de dato.
- Integrar los fragmentos mediante una vista global.
- Replicar un catálogo entre nodos a través de un disparador.
- Analizar el comportamiento del sistema ante un nodo fuera de línea o bloqueado.
- Ilustrar el protocolo de confirmación en dos fases (2PC).

## Diseño de la base de datos

| Objeto | Ubicación | Función |
|---|---|---|
| `Empleados_Operativo` | Ambos nodos | Identificación, nombre, cédula y región |
| `Empleados_Confidencial` | Ambos nodos | Salario e historial médico |
| `Departamentos` | Ambos nodos | Catálogo replicado |
| `Vista_Global_Empleados` | `Nodo_Sierra` | Reconstrucción de los datos de ambos nodos |
| `trg_Replica_Departamentos` | `Nodo_Sierra` | Replicación de Sierra hacia Costa |
| `sp_ContratarEmpleado_Costa` | `Nodo_Costa` | Registro transaccional de empleados |

### Fragmentación

- **Horizontal:** cada nodo almacena únicamente los empleados de su región.
- **Vertical:** los datos operativos se separan de los confidenciales y se relacionan mediante `ID`.

### Restricciones de integridad

| Nodo | Región permitida | Rango de ID |
|---|---|---|
| `Nodo_Sierra` | Sierra | 1 a 999 |
| `Nodo_Costa` | Costa | 1000 a 1999 |

Además, se exige un salario mayor que cero y una cédula única dentro de cada nodo.

## Requisitos

- SQL Server 2016 SP1 o superior.
- SQL Server Management Studio (SSMS) u otra herramienta compatible con el separador `GO`.
- Permisos para crear, modificar y eliminar bases de datos.

## Ejecución

> **Advertencia:** el script elimina las bases `Nodo_Sierra` y `Nodo_Costa` si ya existen. Debe ejecutarse solo en un entorno de prueba.

1. Clonar el repositorio:

   ```bash
   git clone https://github.com/Camxeroth/El-Escenario-de-Negocio.git
   ```

2. Abrir `SCRIPTAA5.sql` en SSMS.
3. Ejecutar el script por bloques, en el orden en que aparecen, para observar cada resultado.
4. Realizar el experimento de bloqueo, que está comentado en el script, con dos ventanas de consulta.

## Pruebas incluidas

| Prueba | Resultado esperado |
|---|---|
| Insertar un empleado de la Sierra en el nodo Costa | Rechazo por restricción `CHECK` |
| Insertar, actualizar y eliminar departamentos en Sierra | Los cambios se reflejan en Costa |
| Insertar un departamento con Costa fuera de línea | La operación falla y no persiste en Sierra |
| Insertar con el catálogo de Costa bloqueado | Error 1222 tras 5 segundos de espera |
| Contratar un empleado con datos válidos | Confirmación (`COMMIT`) |
| Contratar un empleado con salario negativo | Reversión completa (`ROLLBACK`) |
| Contratar un empleado con un ID duplicado | Reversión; se conserva el registro original |

## Alcance y limitaciones

- Los dos nodos residen en la misma instancia, por lo que no se reproducen condiciones reales de red.
- El procedimiento simula las fases de 2PC con una transacción local; no utiliza un coordinador distribuido como MS DTC.
- La replicación es unidireccional. Los cambios realizados directamente en Costa no se propagan a Sierra.
- La separación de los datos confidenciales es estructural. El script no define roles, permisos ni cifrado, y la vista global expone todas las columnas.

## Conclusiones

La práctica muestra que la fragmentación permite ubicar los datos según su región y que una vista puede ocultar esa distribución al usuario. También evidencia que la replicación síncrona favorece la consistencia a costa de la disponibilidad: si el nodo réplica no responde, la escritura en el nodo principal no puede completarse.
