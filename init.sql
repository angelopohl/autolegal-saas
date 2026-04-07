-- ==========================================
-- PASO 0: Creación de la Base de Datos
-- ==========================================
-- Nota Técnica para tu despliegue:
-- Si levantas esto con Docker (como pide el curso), la BD se crea sola
-- usando la variable de entorno POSTGRES_DB=autolegal_db en el docker-compose.yml.
-- Si ejecutas este script a mano, corre esta línea primero, conéctate a "autolegal_db"
-- y luego ejecuta el resto del script.

CREATE DATABASE autolegal_db;

-- (Si usas la terminal psql, el comando para conectarte es: \c autolegal_db)

-- ==========================================
-- PASO 1: Extensiones y Limpieza
-- ==========================================
-- Habilitar la extensión para generar UUIDs nativos
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Limpiar tablas si ya existen (Garantiza que el script sea idempotente)
DROP TABLE IF EXISTS analysis_results CASCADE;
DROP TABLE IF EXISTS documents CASCADE;
DROP TABLE IF EXISTS users CASCADE;
DROP TABLE IF EXISTS customers CASCADE;

-- ==========================================
-- PASO 2: Entidades Relacionales (Negocio)
-- ==========================================
-- Crear tabla de Clientes (B2B)
CREATE TABLE customers (
                           id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
                           name VARCHAR(255) NOT NULL,
                           api_key VARCHAR(255) UNIQUE NOT NULL,
                           plan_type VARCHAR(50) DEFAULT 'FREE',
                           created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Crear tabla de Usuarios (Pertenecientes a un Cliente)
CREATE TABLE users (
                       id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
                       customer_id UUID NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
                       email VARCHAR(255) UNIQUE NOT NULL,
                       role VARCHAR(50) DEFAULT 'LEGAL_REVIEWER',
                       created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Crear tabla de Documentos (El registro maestro para el Bus de Eventos)
CREATE TABLE documents (
                           id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
                           customer_id UUID NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
                           file_name VARCHAR(255) NOT NULL,
                           status VARCHAR(50) DEFAULT 'UPLOADED', -- Estados: UPLOADED, PROCESSING, COMPLETED, FAILED
                           created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
                           updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- ==========================================
-- PASO 3: Entidad Documental (No Relacional / IA)
-- ==========================================
-- Crear tabla de Resultados (El modelo No Relacional dentro de Postgres)
CREATE TABLE analysis_results (
                                  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
                                  document_id UUID NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
                                  raw_analysis JSONB NOT NULL, -- Aquí se guarda el JSON completo de la IA
                                  processed_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- ==========================================
-- PASO 4: Índices de Rendimiento (Escalabilidad)
-- ==========================================
-- Índice para buscar rápido los documentos de un cliente específico
CREATE INDEX idx_documents_customer_id ON documents(customer_id);

-- Índice GIN para buscar DENTRO del JSON de forma ultra rápida
CREATE INDEX idx_analysis_results_jsonb ON analysis_results USING GIN (raw_analysis);
