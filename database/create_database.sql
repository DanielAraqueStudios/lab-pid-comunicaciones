-- ===============================================
-- PostgreSQL Database Schema for PID Control System
-- Universidad Nueva Granada - Mecatronics Lab
-- ===============================================

-- Create database (run this first as superuser)
-- CREATE DATABASE pid_control_system;
-- \c pid_control_system;

-- ===============================================
-- TABLE 1: sensor_data (Main time-series data)
-- ===============================================
CREATE TABLE sensor_data (
    id SERIAL PRIMARY KEY,
    timestamp TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    temperature DECIMAL(5,2) NOT NULL,
    setpoint DECIMAL(5,2) NOT NULL,
    pid_output DECIMAL(8,4) NOT NULL,
    pid_kp DECIMAL(8,4) NOT NULL DEFAULT 2.0,
    pid_ki DECIMAL(8,4) NOT NULL DEFAULT 0.1,
    pid_kd DECIMAL(8,4) NOT NULL DEFAULT 0.5,
    heater_state BOOLEAN NOT NULL DEFAULT FALSE,
    fan_state BOOLEAN NOT NULL DEFAULT FALSE,
    system_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    error_value DECIMAL(8,4) GENERATED ALWAYS AS (setpoint - temperature) STORED,
    session_id VARCHAR(50),
    device_id VARCHAR(50) DEFAULT 'ESP32-S3-001'
);

-- Index for time-based queries (essential for time-series data)
CREATE INDEX idx_sensor_data_timestamp ON sensor_data(timestamp DESC);
CREATE INDEX idx_sensor_data_session ON sensor_data(session_id);
CREATE INDEX idx_sensor_data_device ON sensor_data(device_id);

-- ===============================================
-- TABLE 2: system_events (System state changes)
-- ===============================================
CREATE TABLE system_events (
    id SERIAL PRIMARY KEY,
    timestamp TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    event_type VARCHAR(50) NOT NULL, -- 'SYSTEM_START', 'SYSTEM_STOP', 'SETPOINT_CHANGE', 'PID_TUNE', 'ERROR'
    description TEXT,
    old_value DECIMAL(8,4),
    new_value DECIMAL(8,4),
    device_id VARCHAR(50) DEFAULT 'ESP32-S3-001',
    session_id VARCHAR(50)
);

-- Index for event queries
CREATE INDEX idx_system_events_timestamp ON system_events(timestamp DESC);
CREATE INDEX idx_system_events_type ON system_events(event_type);

-- ===============================================
-- TABLE 3: pid_sessions (Control sessions)
-- ===============================================
CREATE TABLE pid_sessions (
    id SERIAL PRIMARY KEY,
    session_id VARCHAR(50) UNIQUE NOT NULL,
    start_time TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    end_time TIMESTAMP WITH TIME ZONE,
    initial_setpoint DECIMAL(5,2),
    initial_kp DECIMAL(8,4),
    initial_ki DECIMAL(8,4),
    initial_kd DECIMAL(8,4),
    device_id VARCHAR(50) DEFAULT 'ESP32-S3-001',
    description TEXT,
    status VARCHAR(20) DEFAULT 'ACTIVE' -- 'ACTIVE', 'COMPLETED', 'STOPPED'
);

-- ===============================================
-- TABLE 4: system_config (Configuration storage)
-- ===============================================
CREATE TABLE system_config (
    id SERIAL PRIMARY KEY,
    config_key VARCHAR(100) UNIQUE NOT NULL,
    config_value TEXT NOT NULL,
    data_type VARCHAR(20) DEFAULT 'STRING', -- 'STRING', 'NUMBER', 'BOOLEAN', 'JSON'
    description TEXT,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Insert default configuration
INSERT INTO system_config (config_key, config_value, data_type, description) VALUES
('default_setpoint', '25.0', 'NUMBER', 'Default temperature setpoint in Celsius'),
('default_kp', '2.0', 'NUMBER', 'Default PID proportional gain'),
('default_ki', '0.1', 'NUMBER', 'Default PID integral gain'),
('default_kd', '0.5', 'NUMBER', 'Default PID derivative gain'),
('sample_interval_ms', '1000', 'NUMBER', 'Data sampling interval in milliseconds'),
('control_deadzone', '5.0', 'NUMBER', 'PID control dead zone in degrees'),
('max_temperature', '100.0', 'NUMBER', 'Maximum safe temperature limit'),
('min_temperature', '0.0', 'NUMBER', 'Minimum temperature limit'),
('system_name', 'ESP32-S3 PID Controller', 'STRING', 'System identification name'),
('firmware_version', '1.0.0', 'STRING', 'Current firmware version');

-- ===============================================
-- VIEWS for easy data access
-- ===============================================

-- View for latest sensor readings
CREATE VIEW latest_sensor_data AS
SELECT * FROM sensor_data 
ORDER BY timestamp DESC 
LIMIT 100;

-- View for recent 5-minute data (as required by lab)
CREATE VIEW recent_5min_data AS
SELECT * FROM sensor_data 
WHERE timestamp >= NOW() - INTERVAL '5 minutes'
ORDER BY timestamp DESC;

-- View for system statistics
CREATE VIEW system_statistics AS
SELECT 
    COUNT(*) as total_readings,
    MIN(timestamp) as first_reading,
    MAX(timestamp) as last_reading,
    AVG(temperature) as avg_temperature,
    MIN(temperature) as min_temperature,
    MAX(temperature) as max_temperature,
    AVG(setpoint) as avg_setpoint,
    AVG(ABS(error_value)) as avg_abs_error,
    COUNT(DISTINCT session_id) as total_sessions,
    COUNT(CASE WHEN heater_state = TRUE THEN 1 END) as heater_on_count,
    COUNT(CASE WHEN fan_state = TRUE THEN 1 END) as fan_on_count
FROM sensor_data;

-- ===============================================
-- STORED PROCEDURES/FUNCTIONS
-- ===============================================

-- Function to insert sensor data
CREATE OR REPLACE FUNCTION insert_sensor_data(
    p_temperature DECIMAL(5,2),
    p_setpoint DECIMAL(5,2),
    p_pid_output DECIMAL(8,4),
    p_pid_kp DECIMAL(8,4) DEFAULT 2.0,
    p_pid_ki DECIMAL(8,4) DEFAULT 0.1,
    p_pid_kd DECIMAL(8,4) DEFAULT 0.5,
    p_heater_state BOOLEAN DEFAULT FALSE,
    p_fan_state BOOLEAN DEFAULT FALSE,
    p_system_enabled BOOLEAN DEFAULT FALSE,
    p_session_id VARCHAR(50) DEFAULT NULL,
    p_device_id VARCHAR(50) DEFAULT 'ESP32-S3-001'
) RETURNS INTEGER AS $$
DECLARE
    new_id INTEGER;
BEGIN
    INSERT INTO sensor_data (
        temperature, setpoint, pid_output, pid_kp, pid_ki, pid_kd,
        heater_state, fan_state, system_enabled, session_id, device_id
    ) VALUES (
        p_temperature, p_setpoint, p_pid_output, p_pid_kp, p_pid_ki, p_pid_kd,
        p_heater_state, p_fan_state, p_system_enabled, p_session_id, p_device_id
    ) RETURNING id INTO new_id;
    
    RETURN new_id;
END;
$$ LANGUAGE plpgsql;

-- Function to get recent data for graphs
CREATE OR REPLACE FUNCTION get_recent_data(
    p_minutes INTEGER DEFAULT 5
) RETURNS TABLE(
    timestamp TIMESTAMP WITH TIME ZONE,
    temperature DECIMAL(5,2),
    setpoint DECIMAL(5,2),
    pid_output DECIMAL(8,4),
    heater_state BOOLEAN,
    fan_state BOOLEAN
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        sd.timestamp,
        sd.temperature,
        sd.setpoint,
        sd.pid_output,
        sd.heater_state,
        sd.fan_state
    FROM sensor_data sd
    WHERE sd.timestamp >= NOW() - (p_minutes || ' minutes')::INTERVAL
    ORDER BY sd.timestamp ASC;
END;
$$ LANGUAGE plpgsql;

-- Function to log system events
CREATE OR REPLACE FUNCTION log_system_event(
    p_event_type VARCHAR(50),
    p_description TEXT DEFAULT NULL,
    p_old_value DECIMAL(8,4) DEFAULT NULL,
    p_new_value DECIMAL(8,4) DEFAULT NULL,
    p_device_id VARCHAR(50) DEFAULT 'ESP32-S3-001',
    p_session_id VARCHAR(50) DEFAULT NULL
) RETURNS INTEGER AS $$
DECLARE
    new_id INTEGER;
BEGIN
    INSERT INTO system_events (
        event_type, description, old_value, new_value, device_id, session_id
    ) VALUES (
        p_event_type, p_description, p_old_value, p_new_value, p_device_id, p_session_id
    ) RETURNING id INTO new_id;
    
    RETURN new_id;
END;
$$ LANGUAGE plpgsql;

-- ===============================================
-- DATA RETENTION POLICIES
-- ===============================================

-- Function to clean old data (keep only last 30 days)
CREATE OR REPLACE FUNCTION cleanup_old_data() RETURNS INTEGER AS $$
DECLARE
    deleted_count INTEGER;
BEGIN
    DELETE FROM sensor_data 
    WHERE timestamp < NOW() - INTERVAL '30 days';
    
    GET DIAGNOSTICS deleted_count = ROW_COUNT;
    
    -- Log cleanup event
    PERFORM log_system_event(
        'DATA_CLEANUP',
        'Cleaned up old sensor data older than 30 days',
        NULL,
        deleted_count::DECIMAL(8,4)
    );
    
    RETURN deleted_count;
END;
$$ LANGUAGE plpgsql;

-- ===============================================
-- SAMPLE DATA (for testing)
-- ===============================================

-- Insert sample data for testing
DO $$
DECLARE
    i INTEGER;
    test_session VARCHAR(50) := 'TEST_SESSION_' || TO_CHAR(NOW(), 'YYYYMMDDHH24MISS');
BEGIN
    FOR i IN 1..50 LOOP
        PERFORM insert_sensor_data(
            20 + (i * 0.1) + (RANDOM() * 2), -- temperature with trend and noise
            25.0, -- setpoint
            (25.0 - (20 + (i * 0.1))) * 2.0, -- simple P controller output
            2.0, 0.1, 0.5, -- PID parameters
            CASE WHEN (25.0 - (20 + (i * 0.1))) > 1 THEN TRUE ELSE FALSE END, -- heater
            FALSE, -- fan
            TRUE, -- system enabled
            test_session
        );
        
        -- Simulate time progression
        UPDATE sensor_data 
        SET timestamp = NOW() - ((50 - i) || ' seconds')::INTERVAL
        WHERE id = (SELECT MAX(id) FROM sensor_data);
    END LOOP;
    
    RAISE NOTICE 'Inserted 50 test records with session ID: %', test_session;
END $$;

-- ===============================================
-- GRANTS AND PERMISSIONS
-- ===============================================

-- Create application user
-- CREATE USER pid_app WITH PASSWORD '12345678';

-- Grant necessary permissions
-- GRANT CONNECT ON DATABASE pid_control_system TO pid_app;
-- GRANT USAGE ON SCHEMA public TO pid_app;
-- GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA public TO pid_app;
-- GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO pid_app;
-- GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO pid_app;

-- ===============================================
-- PERFORMANCE OPTIMIZATIONS
-- ===============================================

-- Enable auto-vacuum for large tables
ALTER TABLE sensor_data SET (
    autovacuum_vacuum_scale_factor = 0.1,
    autovacuum_analyze_scale_factor = 0.1
);

-- Create partial indexes for common queries
CREATE INDEX idx_sensor_data_recent ON sensor_data(timestamp DESC) 
WHERE timestamp >= NOW() - INTERVAL '1 hour';

CREATE INDEX idx_sensor_data_active_session ON sensor_data(session_id, timestamp) 
WHERE session_id IS NOT NULL;

-- ===============================================
-- DATABASE DOCUMENTATION
-- ===============================================

COMMENT ON TABLE sensor_data IS 'Main table storing time-series sensor data from ESP32-S3 PID controller';
COMMENT ON TABLE system_events IS 'Log table for system state changes and events';
COMMENT ON TABLE pid_sessions IS 'Control session tracking table';
COMMENT ON TABLE system_config IS 'System configuration storage';

COMMENT ON COLUMN sensor_data.error_value IS 'Computed error (setpoint - temperature) for analysis';
COMMENT ON COLUMN sensor_data.session_id IS 'Groups related measurements in a control session';
COMMENT ON COLUMN system_events.event_type IS 'Event categories: SYSTEM_START, SYSTEM_STOP, SETPOINT_CHANGE, PID_TUNE, ERROR';

-- ===============================================
-- SUCCESS MESSAGE
-- ===============================================

DO $$
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '=======================================================';
    RAISE NOTICE 'PID Control System Database Created Successfully!';
    RAISE NOTICE '=======================================================';
    RAISE NOTICE 'Database: pid_control_system';
    RAISE NOTICE 'Tables created: sensor_data, system_events, pid_sessions, system_config';
    RAISE NOTICE 'Views created: latest_sensor_data, recent_5min_data, system_statistics';
    RAISE NOTICE 'Functions created: insert_sensor_data, get_recent_data, log_system_event';
    RAISE NOTICE 'Sample data inserted for testing';
    RAISE NOTICE '=======================================================';
    RAISE NOTICE 'Ready for ESP32-S3 PID Controller integration!';
    RAISE NOTICE '=======================================================';
END $$;