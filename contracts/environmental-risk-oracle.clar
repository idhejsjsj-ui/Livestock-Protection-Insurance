;; Environmental Risk Oracle Contract
;; Weather and disease outbreak monitoring affecting livestock populations
;; Provides risk assessment and environmental data for insurance pricing and claims

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_ALREADY_EXISTS (err u409))
(define-constant ERR_INVALID_DATA (err u400))
(define-constant ERR_STALE_DATA (err u408))
(define-constant ERR_ORACLE_OFFLINE (err u503))

;; Risk level constants
(define-constant RISK_MINIMAL u10)
(define-constant RISK_LOW u25)
(define-constant RISK_MODERATE u50)
(define-constant RISK_HIGH u75)
(define-constant RISK_EXTREME u100)

;; Weather event constants
(define-constant WEATHER_CLEAR u1)
(define-constant WEATHER_RAIN u2)
(define-constant WEATHER_STORM u3)
(define-constant WEATHER_DROUGHT u4)
(define-constant WEATHER_FLOOD u5)
(define-constant WEATHER_EXTREME_TEMP u6)
(define-constant WEATHER_HAIL u7)

;; Disease outbreak constants
(define-constant DISEASE_NONE u0)
(define-constant DISEASE_FOOT_MOUTH u1)
(define-constant DISEASE_AVIAN_FLU u2)
(define-constant DISEASE_ANTHRAX u3)
(define-constant DISEASE_BLUETONGUE u4)
(define-constant DISEASE_BSE u5)

;; Data Variables
(define-data-var next-weather-id uint u1)
(define-data-var next-disease-id uint u1)
(define-data-var next-region-id uint u1)
(define-data-var oracle-active bool true)
(define-data-var data-freshness-threshold uint u144) ;; ~24 hours in blocks
(define-data-var global-risk-multiplier uint u100) ;; percentage

;; Data Maps
;; Regional weather data and conditions
(define-map weather-data
  uint ;; weather-id
  {
    region-id: uint,
    weather-type: uint,
    temperature: int, ;; in tenths of celsius
    humidity: uint, ;; percentage
    wind-speed: uint, ;; km/h
    precipitation: uint, ;; mm
    pressure: uint, ;; hPa
    timestamp: uint,
    data-source: (string-ascii 64),
    confidence-score: uint, ;; 1-100
    verified: bool
  }
)

;; Disease outbreak tracking
(define-map disease-outbreaks
  uint ;; disease-id
  {
    region-id: uint,
    disease-type: uint,
    severity-level: uint, ;; 1-5 scale
    affected-radius: uint, ;; km
    confirmed-cases: uint,
    suspected-cases: uint,
    start-date: uint,
    last-update: uint,
    status: (string-ascii 16), ;; active, contained, resolved
    mortality-rate: uint, ;; percentage
    data-source: (string-ascii 64)
  }
)

;; Geographic regions for risk assessment
(define-map regions
  uint ;; region-id
  {
    name: (string-ascii 64),
    country: (string-ascii 32),
    latitude: int, ;; in ten-thousandths of degrees
    longitude: int, ;; in ten-thousandths of degrees
    area-size: uint, ;; square km
    livestock-density: uint, ;; animals per sq km
    base-risk-score: uint,
    last-assessment: uint
  }
)

;; Risk assessment calculations
(define-map risk-assessments
  { region-id: uint, timestamp: uint }
  {
    weather-risk: uint,
    disease-risk: uint,
    combined-risk: uint,
    premium-adjustment: uint, ;; percentage adjustment
    validity-period: uint,
    assessment-confidence: uint
  }
)

;; Authorized data providers (oracles)
(define-map authorized-oracles
  principal
  {
    name: (string-ascii 64),
    data-types: (list 10 uint), ;; types of data this oracle can provide
    trust-score: uint, ;; 1-100
    last-active: uint,
    is-active: bool
  }
)

;; Historical risk events for analysis
(define-map historical-events
  uint ;; event-id
  {
    region-id: uint,
    event-type: uint, ;; weather or disease
    severity: uint,
    duration: uint, ;; blocks
    livestock-impact: uint, ;; estimated percentage affected
    economic-loss: uint, ;; in micro-STX
    start-block: uint,
    end-block: uint
  }
)

;; Private Functions

;; Calculate weather-based risk score
(define-private (calculate-weather-risk (region-id uint) (weather-data-list (list 10 uint)))
  (let (
    (base-risk (get-region-base-risk region-id))
    (weather-factors (fold process-weather-factor weather-data-list u0))
  )
    (if (< (+ base-risk weather-factors) u100)
      (+ base-risk weather-factors)
      u100
    )
  )
)

;; Process individual weather factors
(define-private (process-weather-factor (weather-id uint) (accumulated-risk uint))
  (match (map-get? weather-data weather-id)
    weather-info
    (let (
      (weather-type (get weather-type weather-info))
      (additional-risk (evaluate-weather-impact weather-type weather-info))
    )
      (+ accumulated-risk additional-risk)
    )
    accumulated-risk
  )
)

;; Evaluate weather impact on livestock
(define-private (evaluate-weather-impact (weather-type uint) (weather-info (tuple (region-id uint) (weather-type uint) (temperature int) (humidity uint) (wind-speed uint) (precipitation uint) (pressure uint) (timestamp uint) (data-source (string-ascii 64)) (confidence-score uint) (verified bool))))
  (let (
    (temp (get temperature weather-info))
    (humidity (get humidity weather-info))
    (wind (get wind-speed weather-info))
    (rain (get precipitation weather-info))
  )
    (if (is-eq weather-type WEATHER_EXTREME_TEMP)
      (if (or (< temp -100) (> temp 450)) ;; -10C or 45C
        u30
        u10
      )
      (if (is-eq weather-type WEATHER_STORM)
        (if (> wind u80)
          u25
          u15
        )
        (if (is-eq weather-type WEATHER_FLOOD)
          (if (> rain u100)
            u35
            u20
          )
          (if (is-eq weather-type WEATHER_DROUGHT)
            u20
            u5
          )
        )
      )
    )
  )
)

;; Calculate disease outbreak risk
(define-private (calculate-disease-risk (region-id uint))
  (let (
    (active-outbreaks (get-active-outbreaks-in-region region-id))
    (base-disease-risk u10)
  )
    (fold process-disease-outbreak active-outbreaks base-disease-risk)
  )
)

;; Process individual disease outbreaks
(define-private (process-disease-outbreak (disease-id uint) (accumulated-risk uint))
  (match (map-get? disease-outbreaks disease-id)
    outbreak-info
    (let (
      (severity (get severity-level outbreak-info))
      (mortality-rate (get mortality-rate outbreak-info))
      (disease-risk (+ (* severity u10) (/ mortality-rate u2)))
    )
      (+ accumulated-risk disease-risk)
    )
    accumulated-risk
  )
)

;; Get base risk score for a region
(define-private (get-region-base-risk (region-id uint))
  (match (map-get? regions region-id)
    region-info (get base-risk-score region-info)
    u25 ;; default moderate risk if region not found
  )
)

;; Get active disease outbreaks in region
(define-private (get-active-outbreaks-in-region (region-id uint))
  ;; Simplified - would normally query all disease outbreaks
  (list u1 u2 u3 u4 u5)
)

;; Validate data freshness
(define-private (is-data-fresh (timestamp uint))
  (<= (- stacks-block-height timestamp) (var-get data-freshness-threshold))
)

;; Public Functions

;; Register new geographic region
(define-public (register-region
    (name (string-ascii 64))
    (country (string-ascii 32))
    (latitude int)
    (longitude int)
    (area-size uint)
    (livestock-density uint)
  )
  (let (
    (region-id (var-get next-region-id))
  )
    (if (is-eq tx-sender CONTRACT_OWNER)
      (begin
        (map-set regions region-id {
          name: name,
          country: country,
          latitude: latitude,
          longitude: longitude,
          area-size: area-size,
          livestock-density: livestock-density,
          base-risk-score: (calculate-base-risk-from-density livestock-density),
          last-assessment: stacks-block-height
        })
        (var-set next-region-id (+ region-id u1))
        (ok region-id)
      )
      ERR_UNAUTHORIZED
    )
  )
)

;; Calculate base risk from livestock density
(define-private (calculate-base-risk-from-density (density uint))
  (if (> density u100)
    RISK_HIGH
    (if (> density u50)
      RISK_MODERATE
      (if (> density u20)
        RISK_LOW
        RISK_MINIMAL
      )
    )
  )
)

;; Submit weather data (oracle function)
(define-public (submit-weather-data
    (region-id uint)
    (weather-type uint)
    (temperature int)
    (humidity uint)
    (wind-speed uint)
    (precipitation uint)
    (pressure uint)
    (data-source (string-ascii 64))
    (confidence-score uint)
  )
  (let (
    (weather-id (var-get next-weather-id))
    (oracle-info (map-get? authorized-oracles tx-sender))
  )
    (if (and 
        (is-some oracle-info)
        (get is-active (unwrap-panic oracle-info))
        (<= confidence-score u100)
        (>= confidence-score u50) ;; minimum confidence threshold
      )
      (begin
        (map-set weather-data weather-id {
          region-id: region-id,
          weather-type: weather-type,
          temperature: temperature,
          humidity: humidity,
          wind-speed: wind-speed,
          precipitation: precipitation,
          pressure: pressure,
          timestamp: stacks-block-height,
          data-source: data-source,
          confidence-score: confidence-score,
          verified: false
        })
        (var-set next-weather-id (+ weather-id u1))
        ;; Update oracle last-active timestamp
        (map-set authorized-oracles tx-sender 
          (merge (unwrap-panic oracle-info) { last-active: stacks-block-height })
        )
        (ok weather-id)
      )
      ERR_UNAUTHORIZED
    )
  )
)

;; Report disease outbreak
(define-public (report-disease-outbreak
    (region-id uint)
    (disease-type uint)
    (severity-level uint)
    (affected-radius uint)
    (confirmed-cases uint)
    (suspected-cases uint)
    (mortality-rate uint)
    (data-source (string-ascii 64))
  )
  (let (
    (disease-id (var-get next-disease-id))
    (oracle-info (map-get? authorized-oracles tx-sender))
  )
    (if (and 
        (is-some oracle-info)
        (get is-active (unwrap-panic oracle-info))
        (<= severity-level u5)
        (>= severity-level u1)
      )
      (begin
        (map-set disease-outbreaks disease-id {
          region-id: region-id,
          disease-type: disease-type,
          severity-level: severity-level,
          affected-radius: affected-radius,
          confirmed-cases: confirmed-cases,
          suspected-cases: suspected-cases,
          start-date: stacks-block-height,
          last-update: stacks-block-height,
          status: "active",
          mortality-rate: mortality-rate,
          data-source: data-source
        })
        (var-set next-disease-id (+ disease-id u1))
        (ok disease-id)
      )
      ERR_UNAUTHORIZED
    )
  )
)

;; Generate comprehensive risk assessment
(define-public (generate-risk-assessment (region-id uint))
  (let (
    (weather-risk (calculate-weather-risk region-id (list u1 u2 u3)))
    (disease-risk (calculate-disease-risk region-id))
    (combined-risk (/ (+ weather-risk disease-risk) u2))
    (premium-adjustment (calculate-premium-adjustment combined-risk))
  )
    (if (or 
        (is-eq tx-sender CONTRACT_OWNER)
        (is-some (map-get? authorized-oracles tx-sender))
      )
      (begin
        (map-set risk-assessments { region-id: region-id, timestamp: stacks-block-height } {
          weather-risk: weather-risk,
          disease-risk: disease-risk,
          combined-risk: combined-risk,
          premium-adjustment: premium-adjustment,
          validity-period: u144, ;; 24 hours
          assessment-confidence: u85
        })
        (ok combined-risk)
      )
      ERR_UNAUTHORIZED
    )
  )
)

;; Calculate premium adjustment based on risk
(define-private (calculate-premium-adjustment (risk-score uint))
  (if (>= risk-score RISK_EXTREME)
    u200 ;; 200% increase
    (if (>= risk-score RISK_HIGH)
      u150 ;; 150% increase
      (if (>= risk-score RISK_MODERATE)
        u120 ;; 120% increase
        (if (>= risk-score RISK_LOW)
          u110 ;; 110% increase
          u100 ;; no change
        )
      )
    )
  )
)

;; Update disease outbreak status
(define-public (update-outbreak-status
    (disease-id uint)
    (new-status (string-ascii 16))
    (confirmed-cases uint)
    (suspected-cases uint)
  )
  (let (
    (outbreak-info (map-get? disease-outbreaks disease-id))
    (oracle-info (map-get? authorized-oracles tx-sender))
  )
    (if (and 
        (is-some outbreak-info)
        (is-some oracle-info)
        (get is-active (unwrap-panic oracle-info))
      )
      (begin
        (map-set disease-outbreaks disease-id 
          (merge (unwrap-panic outbreak-info) {
            confirmed-cases: confirmed-cases,
            suspected-cases: suspected-cases,
            last-update: stacks-block-height,
            status: new-status
          })
        )
        (ok true)
      )
      ERR_UNAUTHORIZED
    )
  )
)

;; Read-only Functions

;; Get weather data by ID
(define-read-only (get-weather-data (weather-id uint))
  (map-get? weather-data weather-id)
)

;; Get disease outbreak information
(define-read-only (get-disease-outbreak (disease-id uint))
  (map-get? disease-outbreaks disease-id)
)

;; Get region information
(define-read-only (get-region-info (region-id uint))
  (map-get? regions region-id)
)

;; Get current risk assessment for region
(define-read-only (get-current-risk-assessment (region-id uint))
  (let (
    (latest-assessment (map-get? risk-assessments { region-id: region-id, timestamp: stacks-block-height }))
  )
    (if (is-some latest-assessment)
      latest-assessment
      ;; Try to find recent assessment within validity period
      (get-recent-risk-assessment region-id)
    )
  )
)

;; Get recent risk assessment (simplified)
(define-private (get-recent-risk-assessment (region-id uint))
  (map-get? risk-assessments { region-id: region-id, timestamp: (- stacks-block-height u1) })
)

;; Check if region has active disease outbreaks
(define-read-only (has-active-outbreaks (region-id uint))
  (> (calculate-disease-risk region-id) RISK_LOW)
)

;; Get premium adjustment for region
(define-read-only (get-premium-adjustment (region-id uint))
  (match (get-current-risk-assessment region-id)
    assessment-data (ok (get premium-adjustment assessment-data))
    ERR_NOT_FOUND
  )
)

;; Administrative Functions

;; Register authorized oracle
(define-public (register-oracle
    (oracle principal)
    (name (string-ascii 64))
    (data-types (list 10 uint))
    (trust-score uint)
  )
  (if (is-eq tx-sender CONTRACT_OWNER)
    (begin
      (map-set authorized-oracles oracle {
        name: name,
        data-types: data-types,
        trust-score: trust-score,
        last-active: stacks-block-height,
        is-active: true
      })
      (ok true)
    )
    ERR_UNAUTHORIZED
  )
)

;; Deactivate oracle
(define-public (deactivate-oracle (oracle principal))
  (let (
    (oracle-info (map-get? authorized-oracles oracle))
  )
    (if (and (is-eq tx-sender CONTRACT_OWNER) (is-some oracle-info))
      (begin
        (map-set authorized-oracles oracle 
          (merge (unwrap-panic oracle-info) { is-active: false })
        )
        (ok true)
      )
      ERR_UNAUTHORIZED
    )
  )
)

;; Update global risk multiplier
(define-public (update-global-risk-multiplier (new-multiplier uint))
  (if (is-eq tx-sender CONTRACT_OWNER)
    (begin
      (var-set global-risk-multiplier new-multiplier)
      (ok true)
    )
    ERR_UNAUTHORIZED
  )
)

;; Emergency pause oracle operations
(define-public (pause-oracle)
  (if (is-eq tx-sender CONTRACT_OWNER)
    (begin
      (var-set oracle-active false)
      (ok true)
    )
    ERR_UNAUTHORIZED
  )
)

;; Resume oracle operations
(define-public (resume-oracle)
  (if (is-eq tx-sender CONTRACT_OWNER)
    (begin
      (var-set oracle-active true)
      (ok true)
    )
    ERR_UNAUTHORIZED
  )
)

