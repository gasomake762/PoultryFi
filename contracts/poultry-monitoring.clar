;; PoultryFi - Blockchain Poultry Farm Monitoring Smart Contract
;; A comprehensive IoT-connected livestock monitoring system for poultry farms
;; Tracks farm registration, poultry management, environmental data, health records, and production metrics

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_INVALID_FARM (err u102))
(define-constant ERR_INVALID_POULTRY (err u103))
(define-constant ERR_INVALID_DATA (err u104))
(define-constant ERR_FARM_INACTIVE (err u105))
(define-constant ERR_INSUFFICIENT_CAPACITY (err u106))
(define-constant ERR_ALREADY_EXISTS (err u107))

;; Data Variables
(define-data-var next-farm-id uint u1)
(define-data-var next-poultry-id uint u1)
(define-data-var next-health-record-id uint u1)
(define-data-var next-environmental-record-id uint u1)
(define-data-var next-production-record-id uint u1)
(define-data-var contract-paused bool false)

;; Data Maps

;; Farm Management
(define-map farms
  { farm-id: uint }
  {
    owner: principal,
    name: (string-ascii 100),
    location: (string-ascii 200),
    capacity: uint,
    current-count: uint,
    registration-date: uint,
    status: (string-ascii 20),
    last-inspection: uint
  }
)

;; Poultry Tracking
(define-map poultry
  { poultry-id: uint }
  {
    farm-id: uint,
    breed: (string-ascii 50),
    count: uint,
    birth-date: uint,
    health-status: (string-ascii 30),
    vaccination-status: (string-ascii 50),
    last-health-check: uint,
    mortality-rate: uint
  }
)

;; Environmental Data
(define-map environmental-data
  { record-id: uint }
  {
    farm-id: uint,
    temperature: uint,
    humidity: uint,
    air-quality: uint,
    light-level: uint,
    timestamp: uint,
    sensor-id: (string-ascii 50)
  }
)

;; Health Records
(define-map health-records
  { record-id: uint }
  {
    poultry-id: uint,
    farm-id: uint,
    health-check-date: uint,
    veterinarian: principal,
    diagnosis: (string-ascii 200),
    treatment: (string-ascii 200),
    medication: (string-ascii 100),
    recovery-status: (string-ascii 30)
  }
)

;; Production Metrics
(define-map production-records
  { record-id: uint }
  {
    farm-id: uint,
    poultry-id: uint,
    production-date: uint,
    egg-count: uint,
    feed-consumed: uint,
    water-consumed: uint,
    production-efficiency: uint
  }
)

;; Farm Access Control
(define-map farm-authorized-users
  { farm-id: uint, user: principal }
  { role: (string-ascii 20), granted-date: uint }
)

;; Alert System
(define-map alerts
  { farm-id: uint, timestamp: uint }
  {
    alert-type: (string-ascii 50),
    severity: (string-ascii 20),
    message: (string-ascii 300),
    resolved: bool,
    resolution-date: uint
  }
)

;; Feed Management
(define-map feed-records
  { farm-id: uint, date: uint }
  {
    feed-type: (string-ascii 50),
    quantity: uint,
    cost: uint,
    supplier: (string-ascii 100),
    nutritional-info: (string-ascii 200)
  }
)

;; Private Functions

;; Check if caller is farm owner
(define-private (is-farm-owner (farm-id uint) (user principal))
  (match (map-get? farms { farm-id: farm-id })
    farm (is-eq (get owner farm) user)
    false
  )
)

;; Check if user has access to farm
(define-private (has-farm-access (farm-id uint) (user principal))
  (or
    (is-farm-owner farm-id user)
    (is-some (map-get? farm-authorized-users { farm-id: farm-id, user: user }))
  )
)

;; Validate farm exists and is active
(define-private (validate-active-farm (farm-id uint))
  (match (map-get? farms { farm-id: farm-id })
    farm (is-eq (get status farm) "active")
    false
  )
)

;; Generate alert for critical conditions
(define-private (create-alert (farm-id uint) (alert-type (string-ascii 50)) (severity (string-ascii 20)) (message (string-ascii 300)))
  (map-set alerts
    { farm-id: farm-id, timestamp: stacks-block-height }
    {
      alert-type: alert-type,
      severity: severity,
      message: message,
      resolved: false,
      resolution-date: u0
    }
  )
)

;; Check environmental thresholds
(define-private (check-environmental-thresholds (farm-id uint) (temperature uint) (humidity uint) (air-quality uint))
  (begin
    ;; Temperature alerts (assuming Fahrenheit)
    (if (or (< temperature u60) (> temperature u85))
      (create-alert farm-id "temperature" "high" "Temperature out of optimal range")
      true
    )
    ;; Humidity alerts
    (if (or (< humidity u40) (> humidity u70))
      (create-alert farm-id "humidity" "medium" "Humidity levels suboptimal")
      true
    )
    ;; Air quality alerts
    (if (< air-quality u70)
      (create-alert farm-id "air-quality" "high" "Poor air quality detected")
      true
    )
  )
)

;; Public Functions

;; Emergency pause contract (owner only)
(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused false)
    (ok true)
  )
)

;; Farm Management Functions

;; Register a new poultry farm
(define-public (register-farm (name (string-ascii 100)) (location (string-ascii 200)) (capacity uint))
  (let
    (
      (farm-id (var-get next-farm-id))
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (> capacity u0) ERR_INVALID_DATA)
    (asserts! (> (len name) u0) ERR_INVALID_DATA)
    
    (map-set farms
      { farm-id: farm-id }
      {
        owner: tx-sender,
        name: name,
        location: location,
        capacity: capacity,
        current-count: u0,
        registration-date: stacks-block-height,
        status: "active",
        last-inspection: u0
      }
    )
    (var-set next-farm-id (+ farm-id u1))
    (ok farm-id)
  )
)

;; Update farm status
(define-public (update-farm-status (farm-id uint) (status (string-ascii 20)))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-farm-owner farm-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-some (map-get? farms { farm-id: farm-id })) ERR_NOT_FOUND)
    
    (match (map-get? farms { farm-id: farm-id })
      farm (begin
        (map-set farms
          { farm-id: farm-id }
          (merge farm { status: status })
        )
        (ok true)
      )
      ERR_NOT_FOUND
    )
  )
)

;; Grant access to farm for veterinarians/inspectors
(define-public (grant-farm-access (farm-id uint) (user principal) (role (string-ascii 20)))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-farm-owner farm-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (validate-active-farm farm-id) ERR_INVALID_FARM)
    
    (map-set farm-authorized-users
      { farm-id: farm-id, user: user }
      { role: role, granted-date: stacks-block-height }
    )
    (ok true)
  )
)

;; Poultry Management Functions

;; Add poultry to farm
(define-public (add-poultry (farm-id uint) (breed (string-ascii 50)) (count uint) (birth-date uint))
  (let
    (
      (poultry-id (var-get next-poultry-id))
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (has-farm-access farm-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (validate-active-farm farm-id) ERR_INVALID_FARM)
    (asserts! (> count u0) ERR_INVALID_DATA)
    
    ;; Check farm capacity
    (match (map-get? farms { farm-id: farm-id })
      farm (begin
        (asserts! (<= (+ (get current-count farm) count) (get capacity farm)) ERR_INSUFFICIENT_CAPACITY)
        
        ;; Add poultry record
        (map-set poultry
          { poultry-id: poultry-id }
          {
            farm-id: farm-id,
            breed: breed,
            count: count,
            birth-date: birth-date,
            health-status: "healthy",
            vaccination-status: "pending",
            last-health-check: u0,
            mortality-rate: u0
          }
        )
        
        ;; Update farm count
        (map-set farms
          { farm-id: farm-id }
          (merge farm { current-count: (+ (get current-count farm) count) })
        )
        
        (var-set next-poultry-id (+ poultry-id u1))
        (ok poultry-id)
      )
      ERR_NOT_FOUND
    )
  )
)

;; Update poultry health status
(define-public (update-poultry-health (poultry-id uint) (health-status (string-ascii 30)) (mortality-count uint))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    
    (match (map-get? poultry { poultry-id: poultry-id })
      bird (begin
        (asserts! (has-farm-access (get farm-id bird) tx-sender) ERR_UNAUTHORIZED)
        
        (map-set poultry
          { poultry-id: poultry-id }
          (merge bird {
            health-status: health-status,
            last-health-check: stacks-block-height,
            mortality-rate: mortality-count
          })
        )
        
        ;; Update farm count if mortalities occurred
        (if (> mortality-count u0)
          (match (map-get? farms { farm-id: (get farm-id bird) })
            farm (map-set farms
              { farm-id: (get farm-id bird) }
              (merge farm { current-count: (- (get current-count farm) mortality-count) })
            )
            false
          )
          true
        )
        
        (ok true)
      )
      ERR_NOT_FOUND
    )
  )
)

;; Environmental Monitoring Functions

;; Record environmental data from IoT sensors
(define-public (record-environmental-data (farm-id uint) (temperature uint) (humidity uint) (air-quality uint) (light-level uint) (sensor-id (string-ascii 50)))
  (let
    (
      (record-id (var-get next-environmental-record-id))
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (has-farm-access farm-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (validate-active-farm farm-id) ERR_INVALID_FARM)
    
    ;; Record environmental data
    (map-set environmental-data
      { record-id: record-id }
      {
        farm-id: farm-id,
        temperature: temperature,
        humidity: humidity,
        air-quality: air-quality,
        light-level: light-level,
        timestamp: stacks-block-height,
        sensor-id: sensor-id
      }
    )
    
    ;; Check thresholds and create alerts if needed
    (check-environmental-thresholds farm-id temperature humidity air-quality)
    
    (var-set next-environmental-record-id (+ record-id u1))
    (ok record-id)
  )
)

;; Health Records Management

;; Add veterinary health record
(define-public (add-health-record (poultry-id uint) (diagnosis (string-ascii 200)) (treatment (string-ascii 200)) (medication (string-ascii 100)))
  (let
    (
      (record-id (var-get next-health-record-id))
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    
    (match (map-get? poultry { poultry-id: poultry-id })
      bird (begin
        (asserts! (has-farm-access (get farm-id bird) tx-sender) ERR_UNAUTHORIZED)
        
        (map-set health-records
          { record-id: record-id }
          {
            poultry-id: poultry-id,
            farm-id: (get farm-id bird),
            health-check-date: stacks-block-height,
            veterinarian: tx-sender,
            diagnosis: diagnosis,
            treatment: treatment,
            medication: medication,
            recovery-status: "in-treatment"
          }
        )
        
        (var-set next-health-record-id (+ record-id u1))
        (ok record-id)
      )
      ERR_NOT_FOUND
    )
  )
)

;; Production Tracking Functions

;; Record daily production metrics
(define-public (record-production (farm-id uint) (poultry-id uint) (egg-count uint) (feed-consumed uint) (water-consumed uint))
  (let
    (
      (record-id (var-get next-production-record-id))
      (efficiency (if (> feed-consumed u0) (/ (* egg-count u100) feed-consumed) u0))
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (has-farm-access farm-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (validate-active-farm farm-id) ERR_INVALID_FARM)
    
    (map-set production-records
      { record-id: record-id }
      {
        farm-id: farm-id,
        poultry-id: poultry-id,
        production-date: stacks-block-height,
        egg-count: egg-count,
        feed-consumed: feed-consumed,
        water-consumed: water-consumed,
        production-efficiency: efficiency
      }
    )
    
    (var-set next-production-record-id (+ record-id u1))
    (ok record-id)
  )
)

;; Feed Management

;; Record feed purchase and usage
(define-public (record-feed-data (farm-id uint) (feed-type (string-ascii 50)) (quantity uint) (cost uint) (supplier (string-ascii 100)))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-farm-owner farm-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (validate-active-farm farm-id) ERR_INVALID_FARM)
    
    (map-set feed-records
      { farm-id: farm-id, date: stacks-block-height }
      {
        feed-type: feed-type,
        quantity: quantity,
        cost: cost,
        supplier: supplier,
        nutritional-info: ""
      }
    )
    (ok true)
  )
)

;; Alert Management

;; Resolve alert
(define-public (resolve-alert (farm-id uint) (timestamp uint))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (has-farm-access farm-id tx-sender) ERR_UNAUTHORIZED)
    
    (match (map-get? alerts { farm-id: farm-id, timestamp: timestamp })
      alert (begin
        (map-set alerts
          { farm-id: farm-id, timestamp: timestamp }
          (merge alert { resolved: true, resolution-date: stacks-block-height })
        )
        (ok true)
      )
      ERR_NOT_FOUND
    )
  )
)

;; Read-only Functions for Data Retrieval

;; Get farm information
(define-read-only (get-farm (farm-id uint))
  (map-get? farms { farm-id: farm-id })
)

;; Get poultry information
(define-read-only (get-poultry (poultry-id uint))
  (map-get? poultry { poultry-id: poultry-id })
)

;; Get latest environmental data for farm
(define-read-only (get-environmental-data (record-id uint))
  (map-get? environmental-data { record-id: record-id })
)

;; Get health record
(define-read-only (get-health-record (record-id uint))
  (map-get? health-records { record-id: record-id })
)

;; Get production record
(define-read-only (get-production-record (record-id uint))
  (map-get? production-records { record-id: record-id })
)

;; Get user access level for farm
(define-read-only (get-farm-access (farm-id uint) (user principal))
  (map-get? farm-authorized-users { farm-id: farm-id, user: user })
)

;; Get alert information
(define-read-only (get-alert (farm-id uint) (timestamp uint))
  (map-get? alerts { farm-id: farm-id, timestamp: timestamp })
)

;; Get contract status
(define-read-only (get-contract-status)
  {
    paused: (var-get contract-paused),
    next-farm-id: (var-get next-farm-id),
    next-poultry-id: (var-get next-poultry-id),
    owner: CONTRACT_OWNER
  }
)

