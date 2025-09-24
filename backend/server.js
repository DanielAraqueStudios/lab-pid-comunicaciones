// ===============================================
// Backend Server for ESP32-S3 PID Control System
// Universidad Nueva Granada - Mechatronics Lab
// ===============================================

const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const compression = require('compression');
const WebSocket = require('ws');
const { Pool } = require('pg');
const Joi = require('joi');
const moment = require('moment');
const { v4: uuidv4 } = require('uuid');

// Load environment variables
require('dotenv').config({ path: '../database/.env' });

// ===============================================
// EXPRESS APP SETUP
// ===============================================

const app = express();
const PORT = process.env.API_PORT || 3000;
const WS_PORT = process.env.WEBSOCKET_PORT || 8081;

// Middleware
app.use(helmet());
app.use(cors({
    origin: process.env.CORS_ORIGIN || '*',
    credentials: true
}));
app.use(compression());
app.use(morgan('combined'));
app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true }));

// ===============================================
// DATABASE CONNECTION
// ===============================================

const dbConfig = {
    host: process.env.DB_HOST || 'localhost',
    port: process.env.DB_PORT || 5432,
    database: process.env.DB_NAME || 'pid_control_system',
    user: process.env.DB_USER || 'postgres',
    password: process.env.DB_PASSWORD || '12345678',
    max: parseInt(process.env.DB_MAX_CONNECTIONS) || 20,
    min: parseInt(process.env.DB_MIN_CONNECTIONS) || 5,
    connectionTimeoutMillis: parseInt(process.env.DB_CONNECTION_TIMEOUT) || 30000,
    idleTimeoutMillis: 30000,
    ssl: false // Set to true for production with SSL
};

const pool = new Pool(dbConfig);

// Test database connection
pool.connect()
    .then(client => {
        console.log('✅ Connected to PostgreSQL database');
        client.release();
    })
    .catch(err => {
        console.error('❌ Database connection error:', err.message);
        process.exit(1);
    });

// ===============================================
// WEBSOCKET SERVER
// ===============================================

const wss = new WebSocket.Server({ port: WS_PORT });
const clients = new Set();

wss.on('connection', (ws, req) => {
    console.log(`📡 WebSocket client connected from ${req.socket.remoteAddress}`);
    clients.add(ws);
    
    // Send welcome message
    ws.send(JSON.stringify({
        type: 'connection',
        message: 'Connected to PID Control System',
        timestamp: new Date().toISOString()
    }));
    
    ws.on('close', () => {
        console.log('📡 WebSocket client disconnected');
        clients.delete(ws);
    });
    
    ws.on('error', (error) => {
        console.error('WebSocket error:', error);
        clients.delete(ws);
    });
});

// Broadcast data to all connected WebSocket clients
function broadcastToClients(data) {
    const message = JSON.stringify(data);
    clients.forEach(client => {
        if (client.readyState === WebSocket.OPEN) {
            client.send(message);
        }
    });
}

console.log(`📡 WebSocket server running on port ${WS_PORT}`);

// ===============================================
// DATA VALIDATION SCHEMAS
// ===============================================

const sensorDataSchema = Joi.object({
    temperature: Joi.number().min(-50).max(200).required(),
    setpoint: Joi.number().min(-50).max(200).required(),
    pid_output: Joi.number().required(),
    pid_kp: Joi.number().min(0).default(2.0),
    pid_ki: Joi.number().min(0).default(0.1),
    pid_kd: Joi.number().min(0).default(0.5),
    heater_state: Joi.boolean().default(false),
    fan_state: Joi.boolean().default(false),
    system_enabled: Joi.boolean().default(false),
    session_id: Joi.string().allow(null),
    device_id: Joi.string().default('ESP32-S3-001')
});

const setpointSchema = Joi.object({
    setpoint: Joi.number().min(-50).max(200).required(),
    device_id: Joi.string().default('ESP32-S3-001')
});

const pidTuningSchema = Joi.object({
    kp: Joi.number().min(0).required(),
    ki: Joi.number().min(0).required(),
    kd: Joi.number().min(0).required(),
    device_id: Joi.string().default('ESP32-S3-001')
});

// ===============================================
// API ROUTES
// ===============================================

// Health check endpoint
app.get('/api/health', async (req, res) => {
    try {
        const result = await pool.query('SELECT NOW() as current_time');
        res.json({
            status: 'healthy',
            timestamp: result.rows[0].current_time,
            database: 'connected',
            websocket_clients: clients.size
        });
    } catch (error) {
        res.status(500).json({
            status: 'unhealthy',
            error: error.message
        });
    }
});

// Get system information
app.get('/api/system/info', async (req, res) => {
    try {
        const statsQuery = `
            SELECT 
                COUNT(*) as total_readings,
                MIN(timestamp) as first_reading,
                MAX(timestamp) as last_reading,
                AVG(temperature)::DECIMAL(5,2) as avg_temperature,
                MIN(temperature) as min_temperature,
                MAX(temperature) as max_temperature,
                AVG(setpoint)::DECIMAL(5,2) as avg_setpoint,
                AVG(ABS(error_value))::DECIMAL(5,2) as avg_abs_error
            FROM sensor_data
            WHERE timestamp >= NOW() - INTERVAL '24 hours'
        `;
        
        const result = await pool.query(statsQuery);
        res.json({
            success: true,
            data: result.rows[0]
        });
    } catch (error) {
        console.error('System info error:', error);
        res.status(500).json({
            success: false,
            error: error.message
        });
    }
});

// POST: Insert sensor data from ESP32
app.post('/api/data/sensor', async (req, res) => {
    try {
        const { error, value } = sensorDataSchema.validate(req.body);
        if (error) {
            return res.status(400).json({
                success: false,
                error: error.details[0].message
            });
        }

        const query = `
            SELECT insert_sensor_data($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11) as id
        `;
        
        const values = [
            value.temperature,
            value.setpoint,
            value.pid_output,
            value.pid_kp,
            value.pid_ki,
            value.pid_kd,
            value.heater_state,
            value.fan_state,
            value.system_enabled,
            value.session_id,
            value.device_id
        ];

        const result = await pool.query(query, values);
        
        // Broadcast to WebSocket clients
        broadcastToClients({
            type: 'sensor_data',
            data: { ...value, id: result.rows[0].id, timestamp: new Date() }
        });

        res.json({
            success: true,
            id: result.rows[0].id,
            message: 'Data inserted successfully'
        });

    } catch (error) {
        console.error('Insert sensor data error:', error);
        res.status(500).json({
            success: false,
            error: error.message
        });
    }
});

// GET: Retrieve recent sensor data (last 5 minutes for lab requirement)
app.get('/api/data/recent/:minutes?', async (req, res) => {
    try {
        const minutes = parseInt(req.params.minutes) || 5;
        
        if (minutes > 1440) { // Limit to 24 hours max
            return res.status(400).json({
                success: false,
                error: 'Maximum 1440 minutes (24 hours) allowed'
            });
        }

        const query = `SELECT * FROM get_recent_data($1) ORDER BY timestamp ASC`;
        const result = await pool.query(query, [minutes]);

        res.json({
            success: true,
            minutes: minutes,
            count: result.rows.length,
            data: result.rows
        });

    } catch (error) {
        console.error('Get recent data error:', error);
        res.status(500).json({
            success: false,
            error: error.message
        });
    }
});

// GET: Latest sensor reading
app.get('/api/data/latest', async (req, res) => {
    try {
        const query = `
            SELECT * FROM sensor_data 
            ORDER BY timestamp DESC 
            LIMIT 1
        `;
        
        const result = await pool.query(query);
        
        if (result.rows.length === 0) {
            return res.status(404).json({
                success: false,
                error: 'No data found'
            });
        }

        res.json({
            success: true,
            data: result.rows[0]
        });

    } catch (error) {
        console.error('Get latest data error:', error);
        res.status(500).json({
            success: false,
            error: error.message
        });
    }
});

// POST: Update setpoint
app.post('/api/control/setpoint', async (req, res) => {
    try {
        const { error, value } = setpointSchema.validate(req.body);
        if (error) {
            return res.status(400).json({
                success: false,
                error: error.details[0].message
            });
        }

        // Log the setpoint change
        const logQuery = `
            SELECT log_system_event($1, $2, NULL, $3, $4, NULL) as id
        `;
        
        await pool.query(logQuery, [
            'SETPOINT_CHANGE',
            `Setpoint changed to ${value.setpoint}°C`,
            value.setpoint,
            value.device_id
        ]);

        // Broadcast to WebSocket clients
        broadcastToClients({
            type: 'setpoint_change',
            data: value
        });

        res.json({
            success: true,
            message: 'Setpoint updated successfully'
        });

    } catch (error) {
        console.error('Update setpoint error:', error);
        res.status(500).json({
            success: false,
            error: error.message
        });
    }
});

// POST: Update PID parameters
app.post('/api/control/pid', async (req, res) => {
    try {
        const { error, value } = pidTuningSchema.validate(req.body);
        if (error) {
            return res.status(400).json({
                success: false,
                error: error.details[0].message
            });
        }

        // Log the PID tuning change
        const logQuery = `
            SELECT log_system_event($1, $2, NULL, NULL, $3, NULL) as id
        `;
        
        await pool.query(logQuery, [
            'PID_TUNE',
            `PID parameters updated: Kp=${value.kp}, Ki=${value.ki}, Kd=${value.kd}`,
            value.device_id
        ]);

        // Broadcast to WebSocket clients
        broadcastToClients({
            type: 'pid_update',
            data: value
        });

        res.json({
            success: true,
            message: 'PID parameters updated successfully'
        });

    } catch (error) {
        console.error('Update PID error:', error);
        res.status(500).json({
            success: false,
            error: error.message
        });
    }
});

// GET: System events log
app.get('/api/events/:limit?', async (req, res) => {
    try {
        const limit = parseInt(req.params.limit) || 50;
        
        if (limit > 1000) {
            return res.status(400).json({
                success: false,
                error: 'Maximum 1000 events allowed'
            });
        }

        const query = `
            SELECT * FROM system_events 
            ORDER BY timestamp DESC 
            LIMIT $1
        `;
        
        const result = await pool.query(query, [limit]);

        res.json({
            success: true,
            count: result.rows.length,
            data: result.rows
        });

    } catch (error) {
        console.error('Get events error:', error);
        res.status(500).json({
            success: false,
            error: error.message
        });
    }
});

// GET: Export data as CSV
app.get('/api/export/csv', async (req, res) => {
    try {
        const hours = parseInt(req.query.hours) || 24;
        
        const query = `
            SELECT 
                timestamp,
                temperature,
                setpoint,
                pid_output,
                heater_state,
                fan_state,
                error_value
            FROM sensor_data 
            WHERE timestamp >= NOW() - INTERVAL '${hours} hours'
            ORDER BY timestamp ASC
        `;
        
        const result = await pool.query(query);
        
        // Convert to CSV format
        const csvHeader = 'timestamp,temperature,setpoint,pid_output,heater_state,fan_state,error_value\n';
        const csvData = result.rows.map(row => 
            `${row.timestamp},${row.temperature},${row.setpoint},${row.pid_output},${row.heater_state},${row.fan_state},${row.error_value}`
        ).join('\n');
        
        res.setHeader('Content-Type', 'text/csv');
        res.setHeader('Content-Disposition', `attachment; filename=pid_data_${hours}h.csv`);
        res.send(csvHeader + csvData);

    } catch (error) {
        console.error('Export CSV error:', error);
        res.status(500).json({
            success: false,
            error: error.message
        });
    }
});

// Error handling middleware
app.use((error, req, res, next) => {
    console.error('Unhandled error:', error);
    res.status(500).json({
        success: false,
        error: 'Internal server error'
    });
});

// 404 handler
app.use((req, res) => {
    res.status(404).json({
        success: false,
        error: 'Endpoint not found'
    });
});

// ===============================================
// SERVER STARTUP
// ===============================================

app.listen(PORT, () => {
    console.log('🚀 ===============================================');
    console.log('🚀 PID Control System Backend Server Started');
    console.log('🚀 ===============================================');
    console.log(`🌐 HTTP API Server: http://localhost:${PORT}`);
    console.log(`📡 WebSocket Server: ws://localhost:${WS_PORT}`);
    console.log(`🗄️ Database: ${dbConfig.database}@${dbConfig.host}:${dbConfig.port}`);
    console.log('🚀 ===============================================');
    console.log('📋 Available endpoints:');
    console.log('   GET  /api/health           - Health check');
    console.log('   GET  /api/system/info      - System statistics');
    console.log('   POST /api/data/sensor      - Insert sensor data');
    console.log('   GET  /api/data/recent/:min - Get recent data');
    console.log('   GET  /api/data/latest      - Get latest reading');
    console.log('   POST /api/control/setpoint - Update setpoint');
    console.log('   POST /api/control/pid      - Update PID params');
    console.log('   GET  /api/events/:limit    - Get system events');
    console.log('   GET  /api/export/csv       - Export data as CSV');
    console.log('🚀 ===============================================');
});

// Graceful shutdown
process.on('SIGTERM', async () => {
    console.log('Shutting down server...');
    await pool.end();
    process.exit(0);
});

process.on('SIGINT', async () => {
    console.log('Shutting down server...');
    await pool.end();
    process.exit(0);
});