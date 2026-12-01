-- Elimina la BD si ya existe
DROP DATABASE IF EXISTS petcontrol;

-- Crea la BD
CREATE DATABASE petcontrol
    -- ----------------------------------------------------------------
    -- CHARACTER SET utf8mb4:
    -- Define el juego de caracteres de la base de datos como utf8mb4. 
    -- Esto es fundamental para que el sistema pueda almacenar sin problemas 
    -- tildes (á, é, í, ó, ú), la letra "ñ" y caracteres especiales comunes 
    -- en español, evitando que los textos se guarden con símbolos extraños. 
    -- Incluso permite guardar emojis si en algún momento lo requirieras.
    -- ----------------------------------------------------------------
    CHARACTER SET utf8mb4
    -- ----------------------------------------------------------------
    -- COLLATE utf8mb4_0900_ai_ci:
    -- Define las reglas de ordenamiento y comparación de texto:
    
    --   ci (Case-Insensitive): Significa que no distingue entre mayúsculas 
    --   y minúsculas. 
    --     - Por ejemplo, si buscas un correo o un nombre, el 
    --       sistema tratará a "Juan" y "juan" exactamente igual.
    
    --   ai (Accent-Insensitive): Significa que no distingue entre acentos. 
    --     - Por ejemplo, al buscar o comparar texto, tratará de forma similar 
    --       letras con o sin tilde (como "Maria" y "María").
    -- ----------------------------------------------------------------
    COLLATE utf8mb4_0900_ai_ci;
    
USE petcontrol;

-- ---------------------------------------------------------------------
-- DELETE ON CASCADE (Borrado en cascada) :
-- El comando DELETE ON CASCADE elimina todos los registros secundarios 
-- creados cuando el registro principal es eliminado.

--  Ejemplo: El usuario y la mascota, si este primero elimina su 
--  cuenta todas las mascotas asociadas a él también se eliminarán
-- ---------------------------------------------------------------------

-- ---------------------------------------------------------------------
-- ON DELETE SET NULL (Establecer como nulo) : 
-- El comando ON DELETE SET NULL no elimina todos los registros secundarios 
-- creados cuando el registro principal es eliminado, solo los modificará y los dejará vacios.

--  Ejemplo: La mascota y el microchip, si el administrador elimina el registro del microchip 
--  la mascota no se borrará, simplemente se actualizará porque la mascota no tendrá un microchip 
--  vinculado.
-- ---------------------------------------------------------------------

-- Crea tabla usuarios
-- Centraliza clientes, veterinarios, recepcionistas y administradores;
-- se conecta con mascotas (como propietario), citas (como veterinario),
-- consultas (como veterinario) y pagos (como cliente o recepcionista).
CREATE TABLE usuarios (
    id_usuario INT AUTO_INCREMENT PRIMARY KEY,
    -- Campos añadidos a partir del formulario de registro de propietario
    tipo_documento ENUM('CC', 'CE', 'TI', 'PAS') DEFAULT 'CC',
    numero_documento VARCHAR(30) UNIQUE,
    nombre VARCHAR(100) NOT NULL,
    apellido VARCHAR(100) NOT NULL,
    correo VARCHAR(150) NOT NULL UNIQUE,
    contraseña VARCHAR(255) NOT NULL, 
    telefono VARCHAR(20),
    -- Usado para los clientes
    direccion VARCHAR(255),  
    -- Usado para los veterinarios
    especialidad VARCHAR(100),
    -- Indica si el usuario cuenta con membresía activa para aplicar descuento en citas
    membresia_activa BOOLEAN DEFAULT FALSE,
    -- Incluye recepcionista por las interfaces de recepción y confirmación de citas/pagos
    rol ENUM('administrador', 'veterinario', 'recepcionista', 'cliente') NOT NULL
);

-- Crea tabla microchips
-- Se vincula en relación 1 a 1 con mascotas (mediante id_microchip en mascotas)
-- y en relación 1 a muchos con escaneos_nfc para registrar lecturas autorizadas.
CREATE TABLE microchips (
    id_microchip INT AUTO_INCREMENT PRIMARY KEY,
    numero_chip VARCHAR(50) NOT NULL UNIQUE,
    fecha_implantacion DATE,
    estado ENUM('activo', 'inactivo', 'perdido') DEFAULT 'activo',
    fabricante VARCHAR(100)
);

-- Crea tabla mascotas
-- Conecta al propietario (usuarios) y al microchip (microchips), y sirve de base
-- para agendar citas y abrir su único historial_medico.
CREATE TABLE mascotas (
    id_mascota INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL,
    especie VARCHAR(50) NOT NULL,
    raza VARCHAR(50),
    sexo ENUM('macho', 'hembra') NOT NULL,
    fecha_nacimiento DATE,
    -- Peso actual de la mascota, visible en la vista "Perfil del Paciente"
    peso_kg DECIMAL(5,2),
    id_cliente INT NOT NULL,
    id_microchip INT UNIQUE,
    -- se une porque la información pertenece al cliente también
    CONSTRAINT fk_mascota_cliente FOREIGN KEY (id_cliente) REFERENCES usuarios(id_usuario) ON DELETE CASCADE,
    -- se une porque la información pertenece al microchip también
    CONSTRAINT fk_mascota_microchip FOREIGN KEY (id_microchip) REFERENCES microchips(id_microchip) ON DELETE SET NULL
);

-- Crea tabla citas
-- Conecta la mascota atendida y el veterinario asignado; sirve de referencia
-- opcional para una consulta médica y de soporte para el registro de pagos de la cita.
CREATE TABLE citas (
    id_cita INT AUTO_INCREMENT PRIMARY KEY,
    id_mascota INT NOT NULL,
    id_veterinario INT NOT NULL,
    fecha DATE NOT NULL,
    hora TIME NOT NULL,
    motivo TEXT NOT NULL,
    -- Incluye 'confirmada' porque en recepción se confirma la cita al gestionar su pago
    estado ENUM('pendiente', 'confirmada', 'atendida', 'cancelada') DEFAULT 'pendiente',
    -- se une porque la información pertenece a mascotas también
    CONSTRAINT fk_cita_mascota FOREIGN KEY (id_mascota) REFERENCES mascotas(id_mascota) ON DELETE CASCADE,
    -- se une porque la información pertenece al usuario también
    CONSTRAINT fk_cita_veterinario FOREIGN KEY (id_veterinario) REFERENCES usuarios(id_usuario) ON DELETE CASCADE
);

-- Crea tabla historial_medico
-- Cada mascota tiene un único historial_medico (UNIQUE en id_mascota) que agrupa
-- todas las consultas médicas realizadas a lo largo del tiempo.
CREATE TABLE historial_medico (
    id_historial INT AUTO_INCREMENT PRIMARY KEY,
    id_mascota INT NOT NULL UNIQUE,
    fecha_apertura DATE NOT NULL,
    observaciones_generales VARCHAR(500),
    -- se une porque la información pertenece a mascotas también
    CONSTRAINT fk_historial_mascota FOREIGN KEY (id_mascota) REFERENCES mascotas(id_mascota) ON DELETE CASCADE
);

-- ---------------------------------------------------------------------
-- IMPORTANTE: Las siguientes 5 tablas que se verán a continuación se necesitan 
-- por separado porque es mejor tener tablas separadas pero siempre conectadas 
-- a donde pertenecen, el cual es el historial de la mascota.
-- Las tablas son: Consultas, Diagnósticos, Tratamientos, Vacunas e Indicaciones
-- ---------------------------------------------------------------------

-- Crea tabla consultas (Cada vez que el veterinario atiende a la mascota)
-- Conecta historial_medico (expediente de la mascota), usuarios (veterinario que atiende)
-- y opcionalmente citas (si proviene de una cita agendada); a su vez es la tabla padre
-- de diagnosticos, tratamientos, vacunas e indicaciones_medicas.
CREATE TABLE consultas (
    id_consulta INT AUTO_INCREMENT PRIMARY KEY,
    id_historial INT NOT NULL,
    id_veterinario INT NOT NULL,
    -- Opcional: vincula la consulta a la cita previa si aplica
    id_cita INT NULL, 
    fecha DATETIME NOT NULL,
    motivo VARCHAR(255) NOT NULL,
    observaciones TEXT,
    -- se une porque la información pertenece al historial_medico también
    CONSTRAINT fk_consulta_historial FOREIGN KEY (id_historial) REFERENCES historial_medico(id_historial) ON DELETE CASCADE,
    -- se une porque la información pertenece a veterinario también
    CONSTRAINT fk_consulta_veterinario FOREIGN KEY (id_veterinario) REFERENCES usuarios(id_usuario) ON DELETE CASCADE,
    -- se une porque la información pertenece a citas también
    CONSTRAINT fk_consulta_cita FOREIGN KEY (id_cita) REFERENCES citas(id_cita) ON DELETE SET NULL
);

-- Crea tabla diagnosticos
-- Se conecta a consultas para registrar uno o más diagnósticos asociados a una atención específica.
CREATE TABLE diagnosticos (
    id_diagnostico INT AUTO_INCREMENT PRIMARY KEY,
    id_consulta INT NOT NULL,
    descripcion TEXT NOT NULL,
    -- se une porque la información pertenece a consultas también
    CONSTRAINT fk_diagnostico_consulta FOREIGN KEY (id_consulta) REFERENCES consultas(id_consulta) ON DELETE CASCADE
);

-- Crea tabla tratamientos
-- Se conecta a consultas para detallar medicamentos, dosis, frecuencia y duración de cada consulta.
CREATE TABLE tratamientos (
    id_tratamiento INT AUTO_INCREMENT PRIMARY KEY,
    id_consulta INT NOT NULL,
    medicamento VARCHAR(150) NOT NULL,
    dosis VARCHAR(100) NOT NULL,
    frecuencia VARCHAR(100) NOT NULL,
    duracion VARCHAR(100) NOT NULL,
    descripcion TEXT,
    -- se une porque la información pertenece a consultas también
    CONSTRAINT fk_tratamiento_consulta FOREIGN KEY (id_consulta) REFERENCES consultas(id_consulta) ON DELETE CASCADE
);

-- Crea tabla vacunas
-- Se conecta a consultas para registrar las vacunas aplicadas durante la atención y su próxima fecha.
CREATE TABLE vacunas (
    id_vacuna INT AUTO_INCREMENT PRIMARY KEY,
    id_consulta INT NOT NULL,
    nombre VARCHAR(100) NOT NULL,
    fecha_aplicacion DATE NOT NULL,
    fecha_proxima DATE,
    observaciones TEXT,
    -- se une porque la información pertenece a consultas también
    CONSTRAINT fk_vacuna_consulta FOREIGN KEY (id_consulta) REFERENCES consultas(id_consulta) ON DELETE CASCADE
);

-- Crea tabla indicaciones_medicas
-- Se conecta a consultas para guardar las instrucciones de cuidado dadas al propietario tras la consulta.
CREATE TABLE indicaciones_medicas (
    id_indicacion INT AUTO_INCREMENT PRIMARY KEY,
    id_consulta INT NOT NULL,
    instrucciones TEXT NOT NULL,
    -- se une porque la información pertenece a consultas también
    CONSTRAINT fk_indicacion_consulta FOREIGN KEY (id_consulta) REFERENCES consultas(id_consulta) ON DELETE CASCADE
);

-- --------------------------------------------
-- Los pagos están únicamente para pagar las citas, 
-- no existe venta de ningún otro tipo
-- --------------------------------------------

-- Crea tabla pagos
-- Conecta al cliente que paga (usuarios), a la cita correspondiente (citas) y al
-- recepcionista que registra/procesa el pago (usuarios); almacena valor base,
-- descuento por membresía, valor final, método de pago y estado.
CREATE TABLE pagos (
    id_pago INT AUTO_INCREMENT PRIMARY KEY,
    id_cliente INT NOT NULL,
    id_cita INT NOT NULL,
    id_recepcionista INT NULL,
    fecha DATETIME DEFAULT CURRENT_TIMESTAMP,
    valor_base DECIMAL(10,2) NOT NULL,
    tiene_membresia BOOLEAN DEFAULT FALSE,
    descuento_aplicado DECIMAL(10,2) DEFAULT 0.00,
    valor_total DECIMAL(10,2) NOT NULL,
    -- Refleja los métodos mostrados en los mockups de recepción (efectivo, PSE y Nequi)
    metodo_pago ENUM('efectivo', 'pse', 'nequi') NOT NULL,
    estado ENUM('pendiente', 'pagado', 'cancelado') DEFAULT 'pendiente',
    -- se une porque la información pertenece a clientes también
    CONSTRAINT fk_pago_cliente FOREIGN KEY (id_cliente) REFERENCES usuarios(id_usuario) ON DELETE CASCADE,
    -- se une porque la información pertenece a citas también
    CONSTRAINT fk_pago_cita FOREIGN KEY (id_cita) REFERENCES citas(id_cita) ON DELETE CASCADE,
    -- se une porque permite identificar qué recepcionista gestionó el pago
    CONSTRAINT fk_pago_recepcionista FOREIGN KEY (id_recepcionista) REFERENCES usuarios(id_usuario) ON DELETE SET NULL
);

-- ---------------------------------------------------------------------
-- IMPORTANTE: Su existencia es para cuando se escanea una mascota perdida y 
-- se otorga permiso de ubicación, se necesita esta tabla para el proceso de la autorización.
-- ---------------------------------------------------------------------

-- Crea tabla escaneos_nfc 
-- Se conecta a microchips para llevar el historial de lecturas NFC de una mascota
-- y registrar ubicación aproximada solo cuando existe autorización.
CREATE TABLE escaneos_nfc (
    id_escaneo INT AUTO_INCREMENT PRIMARY KEY,
    id_microchip INT NOT NULL,
    fecha_hora DATETIME DEFAULT CURRENT_TIMESTAMP,
    -- es necesario para la localización de la mascota
    latitud DECIMAL(10, 8),
    -- es necesario para la localización de la mascota
    longitud DECIMAL(11, 8),
    ubicacion_aproximada VARCHAR(255),
    autorizado BOOLEAN DEFAULT FALSE,
    -- se une porque la información del escaneo le pertenece y la necesita el microchip también
    CONSTRAINT fk_escaneo_microchip FOREIGN KEY (id_microchip) REFERENCES microchips(id_microchip) ON DELETE CASCADE
);

-- ---------------------------------------------------------------------
-- SE USARÁN LOS COMANDOS DE CADA SUBLENGUAJE
-- ---------------------------------------------------------------------

-- ---------------------------------------------------------------------
-- DDL (Data Definition Language - Lenguaje de Definición de Datos)
-- CREATE
-- ALTER
-- DROP
-- ---------------------------------------------------------------------

-- ---------------------------------------------------------------------
-- DML (Data Manipulation Language - Lenguaje de Manipulación de Datos)
-- SELECT
-- INSERT
-- UPDATE
-- DELETE
-- ---------------------------------------------------------------------

-- ---------------------------------------------------------------------
-- IMPORTANTE:Se convertirá en comentario cada comando para ver la aplicación de los mismos.
-- ---------------------------------------------------------------------

-- Inserta usuarios base (clientes, veterinarios, administrador y recepcionista)
INSERT INTO usuarios (tipo_documento, numero_documento, nombre, apellido, correo, contraseña, telefono, direccion, especialidad, membresia_activa, rol) VALUES
('CC', '10101001', 'Carlos', 'Pérez', 'carlos.perez@email.com', 'hashed_pass_1', '3101234567', 'Calle 100 # 15-20', NULL, TRUE, 'cliente'),
('CC', '10101002', 'Ana', 'Gómez', 'ana.gomez@email.com', 'hashed_pass_2', '3209876543', 'Carrera 7 # 45-32', NULL, FALSE, 'cliente'),
('CC', '10101003', 'Luis', 'Rodríguez', 'luis.rodriguez@email.com', 'hashed_pass_3', '3154567890', 'Avenida Boyacá # 80-12', NULL, TRUE, 'cliente'),
('CC', '10101004', 'María', 'Fernández', 'maria.fernandez@email.com', 'hashed_pass_4', '3187654321', 'Calle 50 # 20-30', NULL, FALSE, 'cliente'),
('CC', '10101005', 'Jorge', 'Martínez', 'jorge.martinez@email.com', 'hashed_pass_5', '3112345678', 'Diagonal 23 # 45-67', NULL, TRUE, 'cliente'),
('CC', '10101006', 'Dr. Alberto', 'Rojas', 'alberto.rojas@email.com', 'hashed_pass_6', '3123456789', NULL, 'Cirugía General', FALSE, 'veterinario'),
('CC', '10101007', 'Dra. Sofía', 'Castro', 'sofia.castro@email.com', 'hashed_pass_7', '3134567890', NULL, 'Medicina Interna', FALSE, 'veterinario'),
('CC', '10101008', 'Lucía', 'Torres', 'lucia.torres@email.com', 'hashed_pass_8', '3145678901', 'Calle 127 # 7-45', NULL, TRUE, 'cliente'),
('CC', '10101009', 'Pedro', 'Morales', 'pedro.morales@email.com', 'hashed_pass_9', '3167890123', 'Carrera 15 # 90-12', NULL, FALSE, 'cliente'),
('CC', '10101010', 'Admin', 'Principal', 'admin@petcontrol.com', 'hashed_pass_10', '3000000000', 'Calle 10 # 1-1', NULL, FALSE, 'administrador'),
('CC', '10101011', 'Laura', 'Mendoza', 'laura.recepcion@petcontrol.com', 'hashed_pass_11', '3015551122', 'Calle 10 # 1-1', NULL, FALSE, 'recepcionista');

-- Inserta mascotas vinculadas a sus propietarios (id_cliente); id_microchip inicia en NULL y luego se enlaza
INSERT INTO mascotas (nombre, especie, raza, sexo, fecha_nacimiento, peso_kg, id_cliente, id_microchip) VALUES
('Firulais', 'Canino', 'Labrador', 'macho', '2022-05-10', 28.50, 1, NULL),
('Michi', 'Felino', 'Siamés', 'hembra', '2023-01-15', 4.20, 2, NULL),
('Max', 'Canino', 'Pastor Alemán', 'macho', '2021-08-20', 34.00, 3, NULL),
('Luna', 'Felino', 'Persa', 'hembra', '2023-06-05', 4.80, 4, NULL),
('Rocky', 'Canino', 'Bulldog', 'macho', '2020-11-30', 22.10, 5, NULL),
('Simba', 'Felino', 'Criollo', 'macho', '2022-03-12', 5.10, 8, NULL),
('Kira', 'Canino', 'Golden Retriever', 'hembra', '2023-09-01', 26.00, 9, NULL),
('Toby', 'Canino', 'Beagle', 'macho', '2021-12-04', 11.40, 1, NULL),
('Nala', 'Felino', 'Angora', 'hembra', '2022-07-19', 3.90, 2, NULL),
('Zeus', 'Canino', 'Doberman', 'macho', '2020-04-25', 36.70, 3, NULL);

-- 10 inserts en microchips
INSERT INTO microchips (numero_chip, fecha_implantacion, estado, fabricante) VALUES
('PC-0001001', '2024-01-10', 'activo', 'PetChip Corp'),
('PC-0001002', '2024-02-14', 'activo', 'PetChip Corp'),
('PC-0001003', '2024-03-20', 'activo', 'VetTag Global'),
('PC-0001004', '2024-04-05', 'perdido', 'PetChip Corp'),
('PC-0001005', '2024-05-18', 'activo', 'BioID Vet'),
('PC-0001006', '2024-06-22', 'inactivo', 'VetTag Global'),
('PC-0001007', '2024-07-11', 'activo', 'PetChip Corp'),
('PC-0001008', '2024-08-30', 'activo', 'BioID Vet'),
('PC-0001009', '2024-09-15', 'activo', 'PetChip Corp'),
('PC-0001010', '2024-10-02', 'activo', 'VetTag Global');

-- Asocia cada microchip (id_microchip 1..10) con su respectiva mascota (id_mascota 1..10)
UPDATE mascotas SET id_microchip = 1 WHERE id_mascota = 1;
UPDATE mascotas SET id_microchip = 2 WHERE id_mascota = 2;
UPDATE mascotas SET id_microchip = 3 WHERE id_mascota = 3;
UPDATE mascotas SET id_microchip = 4 WHERE id_mascota = 4;
UPDATE mascotas SET id_microchip = 5 WHERE id_mascota = 5;
UPDATE mascotas SET id_microchip = 6 WHERE id_mascota = 6;
UPDATE mascotas SET id_microchip = 7 WHERE id_mascota = 7;
UPDATE mascotas SET id_microchip = 8 WHERE id_mascota = 8;
UPDATE mascotas SET id_microchip = 9 WHERE id_mascota = 9;
UPDATE mascotas SET id_microchip = 10 WHERE id_mascota = 10;

-- 10 inserts en citas (conecta id_mascota con mascotas e id_veterinario con usuarios)
INSERT INTO citas (id_mascota, id_veterinario, fecha, hora, motivo, estado) VALUES
(1, 6, '2026-11-10', '09:00:00', 'Control general y revisión de piel', 'atendida'),
(2, 7, '2026-11-11', '10:30:00', 'Vacunación anual felina', 'atendida'),
(3, 6, '2026-11-12', '11:00:00', 'Cojera en pata trasera izquierda', 'atendida'),
(4, 7, '2026-11-13', '14:00:00', 'Chequeo digestivo y desparasitación', 'atendida'),
(5, 6, '2026-11-14', '15:30:00', 'Limpieza dental y control respiratorio', 'atendida'),
(6, 7, '2026-11-15', '08:30:00', 'Consulta general de rutina', 'confirmada'),
(7, 6, '2026-11-16', '10:00:00', 'Revisión de oído y vacunación', 'confirmada'),
(8, 7, '2026-11-17', '11:30:00', 'Control de peso y nutrición', 'pendiente'),
(9, 6, '2026-11-18', '13:00:00', 'Evaluación oftalmológica básica', 'pendiente'),
(10, 7, '2026-11-19', '16:00:00', 'Revisión general y refuerzo vacunal', 'cancelada');

-- 10 inserts en historial_medico (conecta id_mascota con mascotas, uno por mascota)
INSERT INTO historial_medico (id_mascota, fecha_apertura, observaciones_generales) VALUES
(1, '2024-01-10', 'Canino activo, sin alergias alimentarias conocidas.'),
(2, '2024-02-14', 'Felina de interior, esquema vacunal en seguimiento.'),
(3, '2024-03-20', 'Canino adulto grande, requiere control articular periódico.'),
(4, '2024-04-05', 'Felina persa, propensa a bolas de pelo y sensibilidad digestiva.'),
(5, '2024-05-18', 'Canino braquicéfalo, vigilar esfuerzo físico en clima cálido.'),
(6, '2024-06-22', 'Felino criollo con buen apetito y conducta estable.'),
(7, '2024-07-11', 'Canina joven, temperamento dócil y buen estado físico.'),
(8, '2024-08-30', 'Canino beagle con tendencia al sobrepeso si no se controla ración.'),
(9, '2024-09-15', 'Felina angora con pelaje denso, cepillado frecuente recomendado.'),
(10, '2024-10-02', 'Canino doberman con controles preventivos al día.');

-- 10 inserts en consultas (conecta historial_medico, usuarios como veterinario y citas cuando aplica)
INSERT INTO consultas (id_historial, id_veterinario, id_cita, fecha, motivo, observaciones) VALUES
(1, 6, 1, '2026-11-10 09:05:00', 'Control general y revisión de piel', 'Mucosas rosadas, leve resequedad en codos.'),
(2, 7, 2, '2026-11-11 10:35:00', 'Vacunación anual felina', 'Paciente alerta y cooperadora durante la revisión.'),
(3, 6, 3, '2026-11-12 11:10:00', 'Cojera en pata trasera izquierda', 'Molestia leve a la extensión en articulación.'),
(4, 7, 4, '2026-11-13 14:15:00', 'Chequeo digestivo y desparasitación', 'Abdomen blando, sin dolor a la palpación.'),
(5, 6, 5, '2026-11-14 15:40:00', 'Limpieza dental y control respiratorio', 'Acumulación moderada de sarro dental.'),
(6, 7, NULL, '2026-11-05 09:20:00', 'Control preventivo inicial', 'Sin signos clínicos anormales.'),
(7, 6, NULL, '2026-11-06 10:50:00', 'Revisión dermatológica leve', 'Piel sana, sin ectoparásitos visibles.'),
(8, 7, NULL, '2026-11-07 12:00:00', 'Ajuste nutricional', 'Se recomienda medir porciones diarias.'),
(9, 6, NULL, '2026-11-08 15:00:00', 'Revisión de pelaje y oídos', 'Conductos auditivos limpios.'),
(10, 7, NULL, '2026-11-09 16:15:00', 'Chequeo general', 'Condición corporal adecuada.');

-- 10 inserts en diagnosticos (cada registro se enlaza a una consulta mediante id_consulta)
INSERT INTO diagnosticos (id_consulta, descripcion) VALUES
(1, 'Dermatitis seca leve sin infección secundaria.'),
(2, 'Paciente sano apto para aplicación de refuerzo vacunal.'),
(3, 'Esguince articular leve en extremidad posterior izquierda.'),
(4, 'Trastorno gastrointestinal leve por cambio de dieta.'),
(5, 'Gingivitis leve con cálculo dental moderado.'),
(6, 'Estado de salud general favorable.'),
(7, 'Irritación cutánea superficial por fricción.'),
(8, 'Ligero sobrepeso corporal sin patología asociada.'),
(9, 'Sin alteraciones óticas ni dermatológicas.'),
(10, 'Salud general estable, sin hallazgos patológicos.');

-- 10 inserts en tratamientos (cada tratamiento pertenece a una consulta mediante id_consulta)
INSERT INTO tratamientos (id_consulta, medicamento, dosis, frecuencia, duracion, descripcion) VALUES
(1, 'Crema hidratante dermatológica veterinaria', 'Capa fina', 'Cada 12 horas', '10 días', 'Aplicar en zonas resecas limpias.'),
(2, 'Antiparasitario interno felino', '1 tableta', 'Dosis única', '1 día', 'Administrar con alimento.'),
(3, 'Meloxicam suspensión oral', '1.5 ml', 'Cada 24 horas', '5 días', 'Dar después de comer.'),
(4, 'Probiótico canino/felino en sobre', '1 sobre', 'Cada 24 horas', '7 días', 'Mezclar con comida húmeda.'),
(5, 'Enjuague bucal enzimático', '2 pulverizaciones', 'Cada 12 horas', '14 días', 'Uso veterinario posterior a alimentación.'),
(6, 'Complejo vitamínico oral', '1 ml', 'Cada 24 horas', '10 días', 'Soporte general.'),
(7, 'Shampoo calmante con avena', '1 baño', 'Cada 7 días', '3 semanas', 'Dejar actuar 5 minutos antes de enjuagar.'),
(8, 'Alimento balanceado control de peso', '180 g/día', 'Dividido en 2 tomas', '30 días', 'Evitar premios calóricos extra.'),
(9, 'Solución limpiadora ótica neutra', '3 gotas por oído', 'Cada 7 días', '2 semanas', 'Secar suavemente el pabellón externo.'),
(10, 'Multivitamínico canino', '1 comprimido', 'Cada 24 horas', '15 días', 'Administrar por vía oral.');

-- 10 inserts en vacunas (cada vacuna aplicada se asocia a su consulta mediante id_consulta)
INSERT INTO vacunas (id_consulta, nombre, fecha_aplicacion, fecha_proxima, observaciones) VALUES
(2, 'Triple Felina', '2026-11-11', '2027-11-11', 'Lote TF-901, sin reacción inmediata.'),
(2, 'Antirrábica Felina', '2026-11-11', '2027-11-11', 'Lote ARF-412, aplicación subcutánea.'),
(1, 'Antirrábica Canina', '2026-11-10', '2027-11-10', 'Lote ARC-205, refuerzo anual.'),
(6, 'Triple Felina', '2026-11-05', '2027-11-05', 'Lote TF-880, aplicación sin novedades.'),
(7, 'Séxtuple Canina', '2026-11-06', '2027-11-06', 'Lote SC-319, esquema vigente.'),
(8, 'Bordetella Canina', '2026-11-07', '2027-05-07', 'Lote BC-118, refuerzo semestral.'),
(9, 'Leucemia Felina', '2026-11-08', '2027-11-08', 'Lote LF-504, tolerancia adecuada.'),
(10, 'Parvovirus y Moquillo', '2026-11-09', '2027-11-09', 'Lote PM-772, aplicación completa.'),
(3, 'Antirrábica Canina', '2026-11-12', '2027-11-12', 'Lote ARC-210, control anual.'),
(5, 'Kennel Cough (Bordetella)', '2026-11-14', '2027-05-14', 'Lote KC-640, prevención respiratoria.');

-- 10 inserts en indicaciones_medicas (cada indicación se enlaza a una consulta mediante id_consulta)
INSERT INTO indicaciones_medicas (id_consulta, instrucciones) VALUES
(1, 'Mantener al paciente en lugar fresco y evitar contacto con superficies ásperas.'),
(2, 'Observar comportamiento durante las próximas 24 horas tras la vacunación.'),
(3, 'Limitar saltos y caminatas largas hasta completar el tratamiento.'),
(4, 'Garantizar agua fresca constante y evitar restos de comida humana.'),
(5, 'Programar profilaxis dental profesional si persiste el sarro.'),
(6, 'Continuar controles periódicos cada 6 meses.'),
(7, 'Secar muy bien el pelaje después de cada baño.'),
(8, 'Pesar a la mascota cada 15 días para evaluar evolución.'),
(9, 'No introducir hisopos profundos en el canal auditivo.'),
(10, 'Mantener rutina de ejercicio moderado y controles al día.');

-- 10 inserts en pagos (conecta cliente, cita y recepcionista; solo citas con membresía y métodos efectivo/pse/nequi)
INSERT INTO pagos (id_cliente, id_cita, id_recepcionista, fecha, valor_base, tiene_membresia, descuento_aplicado, valor_total, metodo_pago, estado) VALUES
(1, 1, 11, '2026-11-10 08:45:00', 65000.00, TRUE, 9750.00, 55250.00, 'pse', 'pagado'),
(2, 2, 11, '2026-11-11 10:15:00', 60000.00, FALSE, 0.00, 60000.00, 'efectivo', 'pagado'),
(3, 3, 11, '2026-11-12 10:40:00', 70000.00, TRUE, 10500.00, 59500.00, 'nequi', 'pagado'),
(4, 4, 11, '2026-11-13 13:50:00', 65000.00, FALSE, 0.00, 65000.00, 'efectivo', 'pagado'),
(5, 5, 11, '2026-11-14 15:10:00', 80000.00, TRUE, 12000.00, 68000.00, 'pse', 'pagado'),
(8, 6, 11, '2026-11-15 08:10:00', 65000.00, TRUE, 9750.00, 55250.00, 'nequi', 'pagado'),
(9, 7, 11, '2026-11-16 09:40:00', 65000.00, FALSE, 0.00, 65000.00, 'efectivo', 'pendiente'),
(1, 8, NULL, '2026-11-17 10:00:00', 65000.00, TRUE, 9750.00, 55250.00, 'pse', 'pendiente'),
(2, 9, NULL, '2026-11-18 11:00:00', 75000.00, FALSE, 0.00, 75000.00, 'nequi', 'pendiente'),
(3, 10, 11, '2026-11-19 14:00:00', 65000.00, TRUE, 9750.00, 55250.00, 'efectivo', 'cancelado');

-- 10 inserts en escaneos_nfc (conecta cada lectura/escaneo con su respectivo microchip mediante id_microchip)
INSERT INTO escaneos_nfc (id_microchip, fecha_hora, latitud, longitud, ubicacion_aproximada, autorizado) VALUES
(1, '2026-11-10 12:15:00', 4.68245100, -74.05123400, 'Chapinero, Bogotá', TRUE),
(2, '2026-11-11 16:20:00', 4.65123000, -74.05891000, 'Quinta Camacho, Bogotá', TRUE),
(3, '2026-11-12 18:05:00', 4.70112000, -74.07150000, 'Engativá, Bogotá', TRUE),
(4, '2026-11-13 11:45:00', 4.63981000, -74.07621000, 'Teusaquillo, Bogotá', TRUE),
(5, '2026-11-14 19:30:00', 4.61234000, -74.08210000, 'Los Mártires, Bogotá', FALSE),
(6, '2026-11-15 09:50:00', 4.71560000, -74.04189000, 'Usaquén, Bogotá', TRUE),
(7, '2026-11-16 14:10:00', 4.66890000, -74.11230000, 'Fontibón, Bogotá', TRUE),
(8, '2026-11-17 17:00:00', 4.68912000, -74.03541000, 'Santa Bárbara, Bogotá', FALSE),
(9, '2026-11-18 13:25:00', 4.64512000, -74.06234000, 'Chapinero Central, Bogotá', TRUE),
(10, '2026-11-19 15:45:00', 4.67543000, -74.09120000, 'Barrios Unidos, Bogotá', TRUE);

ALTER TABLE usuarios ADD COLUMN columna_temporal INT;

ALTER TABLE usuarios DROP COLUMN columna_temporal;

SELECT * FROM usuarios;

INSERT INTO usuarios (tipo_documento, numero_documento, nombre, apellido, correo, contraseña, telefono, direccion, especialidad, membresia_activa, rol) 
VALUES ('CC', '10101012', 'Claudia', 'Ruiz', 'claudia.ruiz@email.com', 'hashed_pass_new', '3191112233', 'Calle 85 # 11-50', NULL, FALSE, 'cliente');

UPDATE usuarios 
SET telefono = '3199999999' 
WHERE correo = 'claudia.ruiz@email.com';

DELETE FROM usuarios 
WHERE correo = 'claudia.ruiz@email.com';

SELECT * FROM mascotas
JOIN usuarios ON mascotas.id_cliente = usuarios.id_usuario;

SELECT * FROM mascotas
JOIN microchips ON mascotas.id_microchip = microchips.id_microchip;

-- ----------------------------------------------------------------------
-- 1. Consultas SELECT y JOIN 
-- ----------------------------------------------------------------------

-- Citas con datos de la mascota y el veterinario
 
-- Se muestra ejemplo para unir información (según los campos requeridos) de las tablas tablas 

SELECT 
    citas.id_cita,
    citas.fecha,
    citas.hora,
    citas.motivo,
    citas.estado,
    mascotas.nombre,
    mascotas.especie,
    mascotas.fecha_nacimiento,
    diagnosticos.descripcion,
    usuarios.nombre,
    usuarios.apellido,
    usuarios.especialidad
FROM citas
JOIN mascotas ON citas.id_mascota = mascotas.id_mascota
JOIN usuarios ON citas.id_veterinario = usuarios.id_usuario; 


-- ----------------------------------------------------------------------
/**En los siguientes dos ejemplos se verá que no importa que uno esté como
llave foránea de otro, se puede usar el join entre los dos porque existe una
conexion entre ambas tablas por llave foránea, solo hay que revisar la conexión de columnas entre ambas
*/
-- ----------------------------------------------------------------------

SELECT 
    historial_medico.fecha_apertura,
    historial_medico.observaciones_generales,
    mascotas.id_mascota,
    mascotas.nombre,
    mascotas.especie,
    mascotas.peso_kg
FROM mascotas
JOIN historial_medico ON historial_medico.id_mascota = mascotas.id_mascota;	

SELECT 
    historial_medico.fecha_apertura,
    historial_medico.observaciones_generales,
    mascotas.id_mascota,
    mascotas.nombre,
    mascotas.especie,
    mascotas.peso_kg
FROM historial_medico
JOIN mascotas ON historial_medico.id_mascota = mascotas.id_mascota;	


-- ----------------------------------------------------

/** Mascotas con su microchip y escaneos NFC registrados.

 A diferencia del normal join, este aunque los datos no tengan datos los rellena con null
 si fuera con el normal no mostraría los datos si no hay en alguna fila */
-- ----------------------------------------------------
SELECT 
    mascotas.id_mascota,
    mascotas.nombre,
    mascotas.especie,
    microchips.numero_chip,
    microchips.estado,
    escaneos_nfc.fecha_hora,
    escaneos_nfc.ubicacion_aproximada,
    escaneos_nfc.autorizado
FROM mascotas
LEFT JOIN microchips ON mascotas.id_microchip = microchips.id_microchip
LEFT JOIN escaneos_nfc ON microchips.id_microchip = escaneos_nfc.id_microchip;


-- ----------------------------------------------------------------------
-- 2. ACTUALIZACIONES y ELIMINACIONES  
-- ----------------------------------------------------------------------

-- Confirmar citas cuyo pago ya está como pagado
UPDATE citas
JOIN pagos ON citas.id_cita = pagos.id_cita
SET citas.estado = 'confirmada'
WHERE pagos.estado = 'pagado' AND citas.estado = 'pendiente';

-- otro ejemplo sobre un solo registro (con id = 1)
UPDATE citas
JOIN pagos ON citas.id_cita = pagos.id_cita
SET citas.estado = 'pendiente' -- o al contrario 'confirmada','atendida','cancelada'
WHERE citas.id_cita = 1;

-- Actualizar el estado de un microchip a perdido
UPDATE microchips
SET estado = 'perdido'
WHERE numero_chip = 'PC-0001001';

-- ----------------------------------------------------------------------
-- 3. Procedimientos Almacenados
-- ----------------------------------------------------------------------

/**
El DELIMITER hace que MySQL lea todo el bloque del código sin que se detenga porque al 
ser un procedimiento almacenado tiene varias sentencias y sin eso lo leería por separado. 
Al final del end donde se coloca // es para ijndicar que hasta ahí acaba el bloque 
del procedimiento almacenado
*/

DELIMITER //

CREATE PROCEDURE stored_procedure_registrar_pago_cita( -- nombre del procedimiento para llamarlo después
-- le damos todos los datos de lso campos a MySQL
    IN parametro_id_cliente INT,
    IN parametro_id_cita INT,
    IN parametro_id_recepcionista INT,
    IN parametro_valor_base DECIMAL(10,2),
    IN parametro_metodo_pago ENUM('efectivo', 'pse', 'nequi')
)
BEGIN
-- empieza guardando en la memoria los datos de la membresía si el cliente la tiene activa
    DECLARE variable_membresia BOOLEAN DEFAULT FALSE;
    DECLARE variable_descuento DECIMAL(10,2) DEFAULT 0.00;
    DECLARE variable_total DECIMAL(10,2);

-- Busca en los usuarios si su membresía es activa, 
-- COALESCE garantiza que si es NULL, se tome como FALSE
    SELECT COALESCE(usuarios.membresia_activa, FALSE)
    INTO variable_membresia
    FROM usuarios
    WHERE usuarios.id_usuario = parametro_id_cliente;

-- Si la membresía está activa procede a calcular el 15% de descuento,
-- si no el descuento queda en 0.00
    IF variable_membresia = TRUE THEN
        SET variable_descuento = ROUND(parametro_valor_base * 0.15, 2);
    END IF;

-- resta el descuento al valor base.
    SET variable_total = parametro_valor_base - variable_descuento;

-- Inserta el registro ya actualizado en tabla pagos con el estado actualizado 'pagado'
    INSERT INTO pagos (
        id_cliente,
        id_cita,
        id_recepcionista,
        valor_base,
        tiene_membresia,
        descuento_aplicado,
        valor_total,
        metodo_pago,
        estado
    ) VALUES (
        parametro_id_cliente,
        parametro_id_cita,
        parametro_id_recepcionista,
        parametro_valor_base,
        variable_membresia,
        variable_descuento,
        variable_total,
        parametro_metodo_pago,
        'pagado'
    );

-- actualiza citas.estado a 'confirmada' si esa cita estaba 'pendiente'
    UPDATE citas
    SET citas.estado = 'confirmada'
    WHERE citas.id_cita = parametro_id_cita AND citas.estado = 'pendiente';
END //

DELIMITER ;

-- Ejemplo de ejecución del procedimiento almacenado:
-- Hacer
CALL stored_procedure_registrar_pago_cita(1, 1, 11, 80000.00, 'pse');

-- Deshace (para el ejemplo)
UPDATE citas
SET citas.estado = 'pendiente'
WHERE citas.id_cita = 1;


-- ---------------------------------------------------------------------
-- 4. Triggers
-- ---------------------------------------------------------------------

DELIMITER //

-- PRIMER TRIGGER

CREATE TRIGGER trigger_despues_insertar_mascota
AFTER INSERT ON mascotas

/** significa que el disparador se ejecutará por cada fila 
insertada (si se insertan 3 mascotas en un mismo INSERT, se ejecuta 3 
veces, una por cada mascota). */
FOR EACH ROW
BEGIN

     /** inserta el nuevo historial usando NEW.id_mascota (que representa el valor 
     recién insertado en mascotas.id_mascota) y CURDATE()(CurrentDATE: la fecha actual del servidor). */
    INSERT INTO historial_medico (id_mascota, fecha_apertura, observaciones_generales)
    VALUES (NEW.id_mascota, CURDATE(), 'Historial abierto automáticamente al registrar la mascota.');
END //



-- SEGUNDO TRIGGER

CREATE TRIGGER trigger_despues_insertar_pago_confirmar_cita
AFTER INSERT ON pagos
FOR EACH ROW
BEGIN
    -- Solo ocurre si la condición se cumple ('pagado')
    IF NEW.estado = 'pagado' THEN
        UPDATE citas
        SET citas.estado = 'confirmada'
        WHERE citas.id_cita = NEW.id_cita AND citas.estado = 'pendiente';
    END IF;
END //

DELIMITER ;

--                        PRUEBAS PRIMER TRIGGER

-- HACER
INSERT INTO mascotas (
	nombre,
	especie,
	raza,
	sexo,
	fecha_nacimiento,
	peso_kg,
	id_cliente,
	id_microchip
) VALUES (
	'MiloPrueba',
	'Canino',
	'Criollo',
	'macho',
	'2024-02-10',
	12.50,
	1,
	NULL
);

-- DESHACER

-- Primero borra el historial asociado a la mascota de ejmplo
DELETE FROM historial_medico
WHERE historial_medico.id_mascota = (
    SELECT mascotas.id_mascota
    FROM mascotas
    WHERE mascotas.nombre = 'MiloPrueba'
);

-- Luego borra la mascota de prueba
DELETE FROM mascotas
WHERE mascotas.nombre = 'MiloPrueba';



--                        PRUEBAS SEGUNDO TRIGGER

-- HACER

INSERT INTO pagos (
    id_cliente,
    id_cita,
    id_recepcionista,
    valor_base,
    tiene_membresia,
    descuento_aplicado,
    valor_total,
    metodo_pago,
    estado
) VALUES (
    1,
    8,
    11,
    65000.00,
    TRUE,
    9750.00,
    55250.00,
    'pse',
    'pagado'
);

-- DESHACER

-- Borra el pago de prueba creado para la cita 8 (revisa su id_pago si se insertó más de uno)
DELETE FROM pagos
WHERE pagos.id_cita = 8
  AND pagos.valor_total = 55250.00
  AND pagos.estado = 'pagado';

-- Devuelve la cita 8 a su estado original
UPDATE citas
SET citas.estado = 'pendiente'
WHERE citas.id_cita = 8;


-- ---------------------------------------------------------------------

/** 5. DCL (DATA CONTROL LANGUAGE - PERMISOS)

DCL (Data Control Language / Lenguaje de Control de Datos) sirve para 
crear usuarios de base de datos y administrar qué permisos tienen sobre 
las tablas y procedimientos de petcontrol (en lugar de que todos se 
conecten como root con acceso total).*/

-- ---------------------------------------------------------------------

-- ++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
/** Crea un usuario llamado app_petcontrol que solo puede conectarse desde la misma 
máquina ('localhost'), protegido con esa contraseña. IF NOT EXISTS evita error si ya existía. */

-- CREATE USER IF NOT EXISTS 'app_petcontrol'@'localhost' IDENTIFIED BY 'ClaveSegura2026*';
-- ++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++

-- ++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
/** Le otorga permisos para leer (SELECT), insertar (INSERT), actualizar (UPDATE) 
y borrar (DELETE) datos en todas las tablas (petcontrol.*) de la base de datos petcontrol.*/

-- GRANT SELECT, INSERT, UPDATE, DELETE ON petcontrol.* TO 'app_petcontrol'@'localhost';
-- ++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++

-- ++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
/** Permite que ese usuario pueda llamar procedimientos como 
stored_procedure_registrar_pago_cita dentro de petcontrol.*/

-- GRANT EXECUTE ON petcontrol.* TO 'app_petcontrol'@'localhost';
-- ++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++

-- ++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
/** Recarga las tablas de permisos en memoria para asegurar que los cambios aplicados 
queden activos de inmediato.*/

-- FLUSH PRIVILEGES;
-- ++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++

-- ++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
/** Revoca el permiso de borrar registros (DELETE) sobre las tablas de petcontrol 
para que la aplicación no elimine datos por accidente. */

-- REVOKE DELETE ON petcontrol.* FROM 'app_petcontrol'@'localhost';

-- FLUSH PRIVILEGES; -- (Recarga...)
-- ++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++



-- ----------------------------------------------------------------------
-- 6. TCL (TRANSACTION CONTROL LANGUAGE - TRANSACCIONES)

/**
Este bloque corresponde a TCL (Transaction Control Language / Lenguaje de Control de Transacciones). 

Sirve para agrupar varias operaciones en una sola unidad lógica ("todo o nada") y decidir 
si se guardan de forma permanente (COMMIT (comprometerse)) o se cancelan y vuelven atrás 
(ROLLBACK (retroceso)).
*/

-- ----------------------------------------------------------------------

-- Ejemplo de transacción con COMMIT
-- comienza el bloque de transacción hasta que se cierre (COMMIT)
START TRANSACTION;

	-- Deja el estado 'pagado' y el repcepcionista que lo atendió que fue el 11
    -- donde el id del pago sea 7
    UPDATE pagos
    SET pagos.estado = 'pendiente', pagos.id_recepcionista = 11
    WHERE pagos.id_pago = 7;
    -- ROLLBACK; (usarlo si quedó mal la inserción)

    -- Deja el estado 'comfirmada' donde el id_cita sea igual a 7
    UPDATE citas
    SET citas.estado = 'confirmada'
    WHERE citas.id_cita = 7;
    -- ROLLBACK; (usarlo si quedó mal la inserción)
    
/** Confirma y guarda permanentemente ambos cambios en la base de datos. 
Al hacerlo, se cierran los cambios de esa transacción y ya quedan aplicados. */
COMMIT; -- (Usarlo solo cuando la inserción se asegure que está correcta)

-- Ejemplo de transacción con ROLLBACK
START TRANSACTION;
    UPDATE mascotas
    SET mascotas.peso_kg = 99.99
    WHERE mascotas.id_mascota = 1;
ROLLBACK;

