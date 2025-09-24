#include <WiFi.h>
#include <WebSocketsServer.h>
#include <ArduinoJson.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <max6675.h>

// Configuración WiFi
const char* ssid = "TU_WIFI";
const char* password = "TU_PASSWORD";

// Configuración del servidor WebSocket
WebSocketsServer webSocket = WebSocketsServer(81);

// Configuración del backend server para base de datos
const char* serverURL = "http://192.168.1.3:3000"; // IP de tu computadora
const String apiEndpoint = "/api/data/sensor";
WiFiClient httpClient;
HTTPClient http;

// Pines del ESP32 S3
#define THERMOCOUPLE_SO   12  // Pin SO (MISO) del MAX6675
#define THERMOCOUPLE_CS   13  // Pin CS del MAX6675  
#define THERMOCOUPLE_SCK  14  // Pin SCK del MAX6675

#define RELAY_HEATER_PIN  17  // Pin para el relé del bombillo (activación LOW)
#define RELAY_FAN_PIN     18  // Pin para el relé del ventilador (activación LOW)

// Objeto para la termocupla
MAX6675 thermocouple(THERMOCOUPLE_SCK, THERMOCOUPLE_CS, THERMOCOUPLE_SO);

// Variables del sistema
float currentTemp = 0.0;
float setpoint = 25.0;
bool heaterState = false;
bool systemEnabled = false;
bool fanState = false;

// Variables del PID
float kp = 2.0, ki = 0.1, kd = 0.5;
float integral = 0.0, lastError = 0.0;
float pidOutput = 0.0;

// Variables para base de datos
String sessionId = "";
const String deviceId = "ESP32-S3-001";
bool databaseEnabled = true;
unsigned long lastDatabaseSend = 0;
const unsigned long databaseSendInterval = 5000; // Enviar a BD cada 5 segundos

// Configuración PWM - No necesaria para relés
// const int pwmFreq = 5000;
// const int pwmChannel = 0;
// const int pwmResolution = 8;

// Tiempo de control
unsigned long lastControlTime = 0;
unsigned long lastDataSend = 0;
const unsigned long controlInterval = 1000; // 1 segundo
const unsigned long dataSendInterval = 2000; // 2 segundos

void setup() {
  Serial.begin(115200);
  
  // Generar ID de sesión único
  sessionId = "SESSION_" + String(millis()) + "_" + String(random(1000, 9999));
  Serial.println("Session ID: " + sessionId);
  
  // Configurar pines
  pinMode(RELAY_HEATER_PIN, OUTPUT);
  pinMode(RELAY_FAN_PIN, OUTPUT);
  
  // Estado inicial - Relés desactivados (estado HIGH = desactivado)
  digitalWrite(RELAY_HEATER_PIN, HIGH); // Relé bombillo apagado
  digitalWrite(RELAY_FAN_PIN, HIGH);    // Relé ventilador apagado
  
  // Conectar WiFi
  WiFi.begin(ssid, password);
  while (WiFi.status() != WL_CONNECTED) {
    delay(1000);
    Serial.println("Conectando a WiFi...");
  }
  Serial.println("WiFi conectado!");
  Serial.print("IP address: ");
  Serial.println(WiFi.localIP());
  
  // Iniciar WebSocket server
  webSocket.begin();
  webSocket.onEvent(webSocketEvent);
  
  // Configurar cliente HTTP para base de datos
  http.setTimeout(5000); // Timeout de 5 segundos
  
  Serial.println("Sistema iniciado");
  Serial.println("Backend server: " + String(serverURL));
  
  // Enviar evento de inicio del sistema a la base de datos
  logSystemEvent("SYSTEM_START", "ESP32-S3 PID Controller started");
}

void loop() {
  webSocket.loop();
  
  unsigned long currentTime = millis();
  
  // Leer temperatura cada intervalo de control
  if (currentTime - lastControlTime >= controlInterval) {
    readTemperature();
    if (systemEnabled) {
      pidControl();
    } else {
      // Sistema deshabilitado, apagar todos los relés
      digitalWrite(RELAY_HEATER_PIN, HIGH); // Apagar bombillo
      digitalWrite(RELAY_FAN_PIN, HIGH);    // Apagar ventilador
      fanState = false;
    }
    lastControlTime = currentTime;
  }
  
  // Enviar datos cada intervalo de envío
  if (currentTime - lastDataSend >= dataSendInterval) {
    sendDataToClients();
    lastDataSend = currentTime;
  }
  
  // Enviar datos a la base de datos cada intervalo especificado
  if (databaseEnabled && (currentTime - lastDatabaseSend >= databaseSendInterval)) {
    sendDataToDatabase();
    lastDatabaseSend = currentTime;
  }
}

void readTemperature() {
  currentTemp = thermocouple.readCelsius();
  if (isnan(currentTemp)) {
    Serial.println("Error leyendo termocupla");
    currentTemp = 0.0;
  }
}

void pidControl() {
  float error = setpoint - currentTemp;
  
  // Integral
  integral += error * (controlInterval / 1000.0);
  
  // Derivativo
  float derivative = (error - lastError) / (controlInterval / 1000.0);
  
  // Salida PID
  pidOutput = kp * error + ki * integral + kd * derivative;
  
  // Limitar integral windup
  if (integral > 100) integral = 100;
  if (integral < -100) integral = -100;
  
  // Controlar actuadores basado en la salida PID
  if (pidOutput > 5) {
    // Necesita calentamiento - activar bombillo si está habilitado
    if (heaterState) {
      digitalWrite(RELAY_HEATER_PIN, LOW); // Activar relé bombillo (LOW = activado)
    }
    // Apagar ventilador
    digitalWrite(RELAY_FAN_PIN, HIGH); // Desactivar relé ventilador (HIGH = desactivado)
    fanState = false;
    
  } else if (pidOutput < -5) {
    // Necesita enfriamiento - activar ventilador
    digitalWrite(RELAY_HEATER_PIN, HIGH); // Desactivar bombillo
    digitalWrite(RELAY_FAN_PIN, LOW);     // Activar relé ventilador (LOW = activado)
    fanState = true;
    
  } else {
    // En rango, apagar ambos actuadores
    digitalWrite(RELAY_HEATER_PIN, HIGH); // Apagar bombillo
    digitalWrite(RELAY_FAN_PIN, HIGH);    // Apagar ventilador
    fanState = false;
  }
  
  lastError = error;
}

void webSocketEvent(uint8_t num, WStype_t type, uint8_t * payload, size_t length) {
  switch(type) {
    case WStype_DISCONNECTED:
      Serial.printf("[%u] Desconectado!\n", num);
      break;
      
    case WStype_CONNECTED: {
      IPAddress ip = webSocket.remoteIP(num);
      Serial.printf("[%u] Conectado desde %d.%d.%d.%d url: %s\n", num, ip[0], ip[1], ip[2], ip[3], payload);
      sendDataToClient(num);
      break;
    }
    
    case WStype_TEXT: {
      Serial.printf("[%u] Recibido: %s\n", num, payload);
      
      DynamicJsonDocument doc(1024);
      deserializeJson(doc, payload);
      
      String command = doc["command"];
      
      if (command == "setSetpoint") {
        float oldSetpoint = setpoint;
        setpoint = doc["value"];
        Serial.printf("Nuevo setpoint: %.2f\n", setpoint);
        
        // Actualizar en la base de datos
        updateSetpointInDatabase(setpoint);
        
        // Log del cambio
        logSystemEvent("SETPOINT_CHANGE", 
                      "Setpoint changed from " + String(oldSetpoint) + " to " + String(setpoint));
      }
      else if (command == "enableHeater") {
        heaterState = true;
        Serial.println("Bombillo habilitado");
      }
      else if (command == "disableHeater") {
        heaterState = false;
        digitalWrite(RELAY_HEATER_PIN, HIGH); // Apagar bombillo inmediatamente
        Serial.println("Bombillo deshabilitado");
      }
      else if (command == "enableSystem") {
        systemEnabled = true;
        integral = 0; // Reset integral
        Serial.println("Sistema habilitado");
        logSystemEvent("SYSTEM_ENABLE", "PID control system enabled");
      }
      else if (command == "disableSystem") {
        systemEnabled = false;
        digitalWrite(RELAY_HEATER_PIN, HIGH); // Apagar bombillo
        digitalWrite(RELAY_FAN_PIN, HIGH);    // Apagar ventilador
        fanState = false;
        Serial.println("Sistema deshabilitado");
        logSystemEvent("SYSTEM_DISABLE", "PID control system disabled");
      }
      else if (command == "setPID") {
        float oldKp = kp, oldKi = ki, oldKd = kd;
        kp = doc["kp"];
        ki = doc["ki"];
        kd = doc["kd"];
        integral = 0; // Reset integral cuando se cambian parámetros
        Serial.printf("PID actualizado: Kp=%.3f, Ki=%.3f, Kd=%.3f\n", kp, ki, kd);
        
        // Actualizar en la base de datos
        updatePIDInDatabase(kp, ki, kd);
        
        // Log del cambio
        logSystemEvent("PID_TUNE", 
                      "PID parameters updated: Kp=" + String(kp) + 
                      ", Ki=" + String(ki) + ", Kd=" + String(kd));
      }
      else if (command == "enableDatabase") {
        databaseEnabled = true;
        Serial.println("Base de datos habilitada");
        logSystemEvent("DB_ENABLE", "Database logging enabled");
      }
      else if (command == "disableDatabase") {
        databaseEnabled = false;
        Serial.println("Base de datos deshabilitada");
      }
      
      sendDataToClients();
      break;
    }
    
    default:
      break;
  }
}

void sendDataToClients() {
  for (uint8_t i = 0; i < webSocket.connectedClients(); i++) {
    sendDataToClient(i);
  }
}

void sendDataToClient(uint8_t clientNum) {
  DynamicJsonDocument doc(1024);
  doc["temperature"] = currentTemp;
  doc["setpoint"] = setpoint;
  doc["pidOutput"] = pidOutput;
  doc["heaterState"] = heaterState;
  doc["systemEnabled"] = systemEnabled;
  doc["heaterRelayState"] = !digitalRead(RELAY_HEATER_PIN); // Invertido porque se activa con LOW
  doc["fanRelayState"] = !digitalRead(RELAY_FAN_PIN);       // Invertido porque se activa con LOW
  doc["fanState"] = fanState;
  doc["timestamp"] = millis();
  doc["sessionId"] = sessionId;
  doc["deviceId"] = deviceId;
  doc["databaseEnabled"] = databaseEnabled;
  
  String jsonString;
  serializeJson(doc, jsonString);
  webSocket.sendTXT(clientNum, jsonString);
}

// ===============================================
// FUNCIONES PARA BASE DE DATOS
// ===============================================

void sendDataToDatabase() {
  if (WiFi.status() != WL_CONNECTED) {
    Serial.println("WiFi no conectado, saltando envío a BD");
    return;
  }
  
  // Crear JSON con datos del sensor
  DynamicJsonDocument doc(1024);
  doc["temperature"] = currentTemp;
  doc["setpoint"] = setpoint;
  doc["pid_output"] = pidOutput;
  doc["pid_kp"] = kp;
  doc["pid_ki"] = ki;
  doc["pid_kd"] = kd;
  doc["heater_state"] = !digitalRead(RELAY_HEATER_PIN); // Estado real del relé
  doc["fan_state"] = !digitalRead(RELAY_FAN_PIN);       // Estado real del relé
  doc["system_enabled"] = systemEnabled;
  doc["session_id"] = sessionId;
  doc["device_id"] = deviceId;
  
  String jsonString;
  serializeJson(doc, jsonString);
  
  // Enviar datos vía HTTP POST
  http.begin(String(serverURL) + apiEndpoint);
  http.addHeader("Content-Type", "application/json");
  http.addHeader("User-Agent", "ESP32-S3-PID-Controller/1.0");
  
  int httpResponseCode = http.POST(jsonString);
  
  if (httpResponseCode > 0) {
    String response = http.getString();
    Serial.printf("BD Response [%d]: %s\n", httpResponseCode, response.c_str());
    
    if (httpResponseCode != 200) {
      Serial.println("Error enviando datos a BD");
    }
  } else {
    Serial.printf("Error HTTP: %s\n", http.errorToString(httpResponseCode).c_str());
  }
  
  http.end();
}

void logSystemEvent(String eventType, String description) {
  if (WiFi.status() != WL_CONNECTED || !databaseEnabled) {
    return;
  }
  
  DynamicJsonDocument doc(512);
  doc["event_type"] = eventType;
  doc["description"] = description;
  doc["device_id"] = deviceId;
  doc["session_id"] = sessionId;
  
  String jsonString;
  serializeJson(doc, jsonString);
  
  // Enviar evento al endpoint de eventos (si existe)
  http.begin(String(serverURL) + "/api/events");
  http.addHeader("Content-Type", "application/json");
  
  int httpResponseCode = http.POST(jsonString);
  
  if (httpResponseCode > 0) {
    Serial.printf("Event logged [%d]: %s\n", httpResponseCode, eventType.c_str());
  } else {
    Serial.printf("Error logging event: %s\n", http.errorToString(httpResponseCode).c_str());
  }
  
  http.end();
}

void updateSetpointInDatabase(float newSetpoint) {
  if (WiFi.status() != WL_CONNECTED || !databaseEnabled) {
    return;
  }
  
  DynamicJsonDocument doc(256);
  doc["setpoint"] = newSetpoint;
  doc["device_id"] = deviceId;
  
  String jsonString;
  serializeJson(doc, jsonString);
  
  http.begin(String(serverURL) + "/api/control/setpoint");
  http.addHeader("Content-Type", "application/json");
  
  int httpResponseCode = http.POST(jsonString);
  
  if (httpResponseCode > 0) {
    Serial.printf("Setpoint updated in DB [%d]: %.2f\n", httpResponseCode, newSetpoint);
  } else {
    Serial.printf("Error updating setpoint: %s\n", http.errorToString(httpResponseCode).c_str());
  }
  
  http.end();
}

void updatePIDInDatabase(float newKp, float newKi, float newKd) {
  if (WiFi.status() != WL_CONNECTED || !databaseEnabled) {
    return;
  }
  
  DynamicJsonDocument doc(256);
  doc["kp"] = newKp;
  doc["ki"] = newKi;
  doc["kd"] = newKd;
  doc["device_id"] = deviceId;
  
  String jsonString;
  serializeJson(doc, jsonString);
  
  http.begin(String(serverURL) + "/api/control/pid");
  http.addHeader("Content-Type", "application/json");
  
  int httpResponseCode = http.POST(jsonString);
  
  if (httpResponseCode > 0) {
    Serial.printf("PID updated in DB [%d]: Kp=%.3f, Ki=%.3f, Kd=%.3f\n", 
                  httpResponseCode, newKp, newKi, newKd);
  } else {
    Serial.printf("Error updating PID: %s\n", http.errorToString(httpResponseCode).c_str());
  }
  
  http.end();
}