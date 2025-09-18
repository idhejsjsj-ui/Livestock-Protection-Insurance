;; Animal Health Monitor Contract
;; IoT-enabled biometric sensor integration for livestock health tracking and mortality detection
;; Manages livestock registration, health monitoring, and mortality event validation

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_ALREADY_EXISTS (err u409))
(define-constant ERR_INVALID_DATA (err u400))
(define-constant ERR_SENSOR_OFFLINE (err u503))
(define-constant ERR_HEALTH_CRITICAL (err u600))

;; Health status constants
(define-constant HEALTH_EXCELLENT u100)
(define-constant HEALTH_GOOD u80)
(define-constant HEALTH_FAIR u60)
(define-constant HEALTH_POOR u40)
(define-constant HEALTH_CRITICAL u20)
(define-constant HEALTH_DECEASED u0)

;; Sensor type constants
(define-constant SENSOR_HEART_RATE u1)
(define-constant SENSOR_BODY_TEMP u2)
(define-constant SENSOR_ACTIVITY u3)
(define-constant SENSOR_GPS u4)
(define-constant SENSOR_WEIGHT u5)

;; Data Variables
(define-data-var next-animal-id uint u1)
(define-data-var next-reading-id uint u1)
(define-data-var contract-paused bool false)
(define-data-var minimum-sensors-required uint u3)

;; Data Maps
;; Animal registration and basic information
(define-map animals
  uint ;; animal-id
  {
    owner: principal,
    species: (string-ascii 32),
    breed: (string-ascii 32),
    birth-date: uint,
    weight: uint,
    chip-id: (string-ascii 64),
    registration-date: uint,
    is-insured: bool,
    current-health-score: uint,
    last-checkup: uint,
    status: (string-ascii 16) ;; active, deceased, missing
  }
)

;; Sensor device registration and management
(define-map sensors
  (string-ascii 64) ;; sensor-id
  {
    animal-id: uint,
    sensor-type: uint,
    manufacturer: (string-ascii 32),
    last-active: uint,
    battery-level: uint,
    is-active: bool,
    calibration-date: uint
  }
)

;; Health readings from IoT sensors
(define-map health-readings
  uint ;; reading-id
  {
    animal-id: uint,
    sensor-id: (string-ascii 64),
    sensor-type: uint,
    reading-value: uint,
    timestamp: uint,
    is-anomaly: bool,
    validated: bool
  }
)

;; Health alerts and warnings
(define-map health-alerts
  uint ;; alert-id
  {
    animal-id: uint,
    alert-type: (string-ascii 32),
    severity: uint, ;; 1-5 scale
    description: (string-ascii 128),
    timestamp: uint,
    resolved: bool
  }
)

;; Authorized sensor operators
(define-map authorized-operators principal bool)

;; Veterinarian registrations
(define-map veterinarians
  principal
  {
    name: (string-ascii 64),
    license-number: (string-ascii 32),
    registration-date: uint,
    is-active: bool
  }
)

;; Private Functions

;; Calculate health score based on multiple sensor readings
(define-private (calculate-health-score (animal-id uint))
  (let (
    (heart-rate-reading (get-latest-reading-by-type animal-id SENSOR_HEART_RATE))
    (temp-reading (get-latest-reading-by-type animal-id SENSOR_BODY_TEMP))
    (activity-reading (get-latest-reading-by-type animal-id SENSOR_ACTIVITY))
  )
    (if (and (is-some heart-rate-reading) (is-some temp-reading) (is-some activity-reading))
      (let (
        (hr-score (evaluate-heart-rate (unwrap-panic heart-rate-reading)))
        (temp-score (evaluate-temperature (unwrap-panic temp-reading)))
        (activity-score (evaluate-activity (unwrap-panic activity-reading)))
      )
        (/ (+ hr-score temp-score activity-score) u3)
      )
      u0
    )
  )
)

;; Evaluate heart rate reading (simplified scoring)
(define-private (evaluate-heart-rate (reading uint))
  (if (and (>= reading u60) (<= reading u100))
    HEALTH_EXCELLENT
    (if (and (>= reading u45) (<= reading u120))
      HEALTH_GOOD
      (if (and (>= reading u30) (<= reading u140))
        HEALTH_FAIR
        HEALTH_POOR
      )
    )
  )
)

;; Evaluate temperature reading (simplified scoring)
(define-private (evaluate-temperature (reading uint))
  (if (and (>= reading u380) (<= reading u390)) ;; 38.0-39.0C in tenths
    HEALTH_EXCELLENT
    (if (and (>= reading u370) (<= reading u400))
      HEALTH_GOOD
      (if (and (>= reading u360) (<= reading u410))
        HEALTH_FAIR
        HEALTH_POOR
      )
    )
  )
)

;; Evaluate activity level reading
(define-private (evaluate-activity (reading uint))
  (if (>= reading u80)
    HEALTH_EXCELLENT
    (if (>= reading u60)
      HEALTH_GOOD
      (if (>= reading u40)
        HEALTH_FAIR
        HEALTH_POOR
      )
    )
  )
)

;; Get latest reading by sensor type
(define-private (get-latest-reading-by-type (animal-id uint) (sensor-type uint))
  (let (
    (current-reading-id (var-get next-reading-id))
  )
    (fold check-reading-type (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10) none)
  )
)

;; Helper function for fold operation
(define-private (check-reading-type (offset uint) (prev-result (optional uint)))
  (if (is-some prev-result)
    prev-result
    (let (
      (reading-id (- (var-get next-reading-id) offset))
      (reading-data (map-get? health-readings reading-id))
    )
      (if (and (is-some reading-data) (is-eq (get sensor-type (unwrap-panic reading-data)) SENSOR_HEART_RATE))
        (some (get reading-value (unwrap-panic reading-data)))
        none
      )
    )
  )
)

;; Public Functions

;; Register a new animal in the system
(define-public (register-animal 
    (species (string-ascii 32))
    (breed (string-ascii 32))
    (birth-date uint)
    (weight uint)
    (chip-id (string-ascii 64))
  )
  (let (
    (animal-id (var-get next-animal-id))
  )
    (if (is-eq (var-get contract-paused) false)
      (begin
        (map-set animals animal-id {
          owner: tx-sender,
          species: species,
          breed: breed,
          birth-date: birth-date,
          weight: weight,
          chip-id: chip-id,
          registration-date: stacks-block-height,
          is-insured: false,
          current-health-score: HEALTH_GOOD,
          last-checkup: stacks-block-height,
          status: "active"
        })
        (var-set next-animal-id (+ animal-id u1))
        (ok animal-id)
      )
      ERR_UNAUTHORIZED
    )
  )
)

;; Register IoT sensor for an animal
(define-public (register-sensor
    (sensor-id (string-ascii 64))
    (animal-id uint)
    (sensor-type uint)
    (manufacturer (string-ascii 32))
  )
  (let (
    (animal-data (map-get? animals animal-id))
  )
    (if (and 
        (is-some animal-data)
        (is-eq (get owner (unwrap-panic animal-data)) tx-sender)
        (is-none (map-get? sensors sensor-id))
      )
      (begin
        (map-set sensors sensor-id {
          animal-id: animal-id,
          sensor-type: sensor-type,
          manufacturer: manufacturer,
          last-active: stacks-block-height,
          battery-level: u100,
          is-active: true,
          calibration-date: stacks-block-height
        })
        (ok true)
      )
      ERR_UNAUTHORIZED
    )
  )
)

;; Record health reading from IoT sensor
(define-public (record-health-reading
    (animal-id uint)
    (sensor-id (string-ascii 64))
    (reading-value uint)
  )
  (let (
    (reading-id (var-get next-reading-id))
    (sensor-data (map-get? sensors sensor-id))
    (animal-data (map-get? animals animal-id))
  )
    (if (and 
        (is-some sensor-data)
        (is-some animal-data)
        (or 
          (default-to false (map-get? authorized-operators tx-sender))
          (is-eq CONTRACT_OWNER tx-sender)
        )
      )
      (let (
        (sensor-info (unwrap-panic sensor-data))
        (is-anomaly (detect-anomaly (get sensor-type sensor-info) reading-value))
      )
        (map-set health-readings reading-id {
          animal-id: animal-id,
          sensor-id: sensor-id,
          sensor-type: (get sensor-type sensor-info),
          reading-value: reading-value,
          timestamp: stacks-block-height,
          is-anomaly: is-anomaly,
          validated: false
        })
        (var-set next-reading-id (+ reading-id u1))
        ;; Update sensor last-active timestamp
        (map-set sensors sensor-id (merge sensor-info { last-active: stacks-block-height }))
        ;; Trigger health alert if anomaly detected
        (if is-anomaly
          (begin
            (unwrap-panic (create-health-alert animal-id "anomaly-detected" u3 "Sensor reading outside normal range"))
            (ok true)
          )
          (ok true)
        )
      )
      ERR_UNAUTHORIZED
    )
  )
)

;; Detect anomalies in sensor readings
(define-private (detect-anomaly (sensor-type uint) (value uint))
  (if (is-eq sensor-type SENSOR_HEART_RATE)
    (or (< value u20) (> value u200))
    (if (is-eq sensor-type SENSOR_BODY_TEMP)
      (or (< value u350) (> value u420))
      (if (is-eq sensor-type SENSOR_ACTIVITY)
        (< value u5)
        false
      )
    )
  )
)

;; Create health alert
(define-private (create-health-alert 
    (animal-id uint)
    (alert-type (string-ascii 32))
    (severity uint)
    (description (string-ascii 128))
  )
  (let (
    (alert-id (var-get next-reading-id))
  )
    (map-set health-alerts alert-id {
      animal-id: animal-id,
      alert-type: alert-type,
      severity: severity,
      description: description,
      timestamp: stacks-block-height,
      resolved: false
    })
    (ok alert-id)
  )
)

;; Validate mortality event
(define-public (validate-mortality (animal-id uint) (vet-signature (string-ascii 128)))
  (let (
    (animal-data (map-get? animals animal-id))
    (vet-info (map-get? veterinarians tx-sender))
  )
    (if (and 
        (is-some animal-data)
        (is-some vet-info)
        (get is-active (unwrap-panic vet-info))
      )
      (begin
        (map-set animals animal-id 
          (merge (unwrap-panic animal-data) {
            status: "deceased",
            current-health-score: HEALTH_DECEASED,
            last-checkup: stacks-block-height
          })
        )
        (create-health-alert animal-id "mortality-confirmed" u5 "Animal mortality validated by veterinarian")
      )
      ERR_UNAUTHORIZED
    )
  )
)

;; Read-only functions

;; Get animal information
(define-read-only (get-animal-info (animal-id uint))
  (map-get? animals animal-id)
)

;; Get sensor information
(define-read-only (get-sensor-info (sensor-id (string-ascii 64)))
  (map-get? sensors sensor-id)
)

;; Get health reading
(define-read-only (get-health-reading (reading-id uint))
  (map-get? health-readings reading-id)
)

;; Get current health score for animal
(define-read-only (get-current-health-score (animal-id uint))
  (match (map-get? animals animal-id)
    animal-data (ok (get current-health-score animal-data))
    ERR_NOT_FOUND
  )
)

;; Administrative functions

;; Add authorized operator
(define-public (add-authorized-operator (operator principal))
  (if (is-eq tx-sender CONTRACT_OWNER)
    (begin
      (map-set authorized-operators operator true)
      (ok true)
    )
    ERR_UNAUTHORIZED
  )
)

;; Register veterinarian
(define-public (register-veterinarian 
    (vet principal)
    (name (string-ascii 64))
    (license-number (string-ascii 32))
  )
  (if (is-eq tx-sender CONTRACT_OWNER)
    (begin
      (map-set veterinarians vet {
        name: name,
        license-number: license-number,
        registration-date: stacks-block-height,
        is-active: true
      })
      (ok true)
    )
    ERR_UNAUTHORIZED
  )
)

;; Emergency pause contract
(define-public (pause-contract)
  (if (is-eq tx-sender CONTRACT_OWNER)
    (begin
      (var-set contract-paused true)
      (ok true)
    )
    ERR_UNAUTHORIZED
  )
)

;; Resume contract operations
(define-public (resume-contract)
  (if (is-eq tx-sender CONTRACT_OWNER)
    (begin
      (var-set contract-paused false)
      (ok true)
    )
    ERR_UNAUTHORIZED
  )
)

