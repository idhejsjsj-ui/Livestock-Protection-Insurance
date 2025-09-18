;; Mortality Claim Processor Contract
;; Automated claim validation and payout for livestock mortality events
;; Handles insurance policies, premium collection, and automated claim processing

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_ALREADY_EXISTS (err u409))
(define-constant ERR_INVALID_DATA (err u400))
(define-constant ERR_INSUFFICIENT_FUNDS (err u402))
(define-constant ERR_CLAIM_EXPIRED (err u410))
(define-constant ERR_POLICY_INACTIVE (err u412))
(define-constant ERR_CLAIM_ALREADY_PROCESSED (err u413))

;; Policy status constants
(define-constant POLICY_ACTIVE u1)
(define-constant POLICY_EXPIRED u2)
(define-constant POLICY_CANCELLED u3)
(define-constant POLICY_SUSPENDED u4)

;; Claim status constants
(define-constant CLAIM_PENDING u1)
(define-constant CLAIM_UNDER_REVIEW u2)
(define-constant CLAIM_APPROVED u3)
(define-constant CLAIM_REJECTED u4)
(define-constant CLAIM_PAID u5)
(define-constant CLAIM_DISPUTED u6)

;; Coverage type constants
(define-constant COVERAGE_MORTALITY u1)
(define-constant COVERAGE_ACCIDENT u2)
(define-constant COVERAGE_DISEASE u3)
(define-constant COVERAGE_THEFT u4)
(define-constant COVERAGE_NATURAL_DISASTER u5)

;; Premium calculation constants
(define-constant BASE_PREMIUM_RATE u100) ;; 1% of coverage amount
(define-constant MINIMUM_PREMIUM u10000) ;; 0.01 STX in micro-STX
(define-constant MAXIMUM_COVERAGE u100000000) ;; 100 STX in micro-STX

;; Data Variables
(define-data-var next-policy-id uint u1)
(define-data-var next-claim-id uint u1)
(define-data-var contract-paused bool false)
(define-data-var total-premiums-collected uint u0)
(define-data-var total-claims-paid uint u0)
(define-data-var claim-processing-fee uint u1000) ;; 0.001 STX
(define-data-var auto-approval-threshold uint u10000000) ;; 10 STX

;; Data Maps
;; Insurance policies for livestock
(define-map insurance-policies
  uint ;; policy-id
  {
    animal-id: uint,
    policyholder: principal,
    coverage-amount: uint, ;; in micro-STX
    premium-amount: uint, ;; per period
    coverage-types: (list 5 uint),
    policy-start: uint,
    policy-end: uint,
    premium-frequency: uint, ;; blocks between payments
    last-premium-payment: uint,
    status: uint,
    deductible: uint,
    region-id: uint
  }
)

;; Claim submissions and processing
(define-map mortality-claims
  uint ;; claim-id
  {
    policy-id: uint,
    animal-id: uint,
    claimant: principal,
    claim-amount: uint,
    incident-date: uint,
    submission-date: uint,
    claim-type: uint,
    cause-of-death: (string-ascii 64),
    status: uint,
    evidence-hash: (string-ascii 64),
    vet-verification: bool,
    auto-approved: bool,
    payout-amount: uint,
    processing-notes: (string-ascii 256)
  }
)

;; Premium payment history
(define-map premium-payments
  { policy-id: uint, payment-id: uint }
  {
    amount: uint,
    payment-date: uint,
    period-covered: uint,
    late-fee: uint,
    payment-method: (string-ascii 32)
  }
)

;; Risk adjustments per policy
(define-map policy-risk-adjustments
  uint ;; policy-id
  {
    base-multiplier: uint, ;; percentage
    regional-multiplier: uint,
    health-multiplier: uint,
    environmental-multiplier: uint,
    total-adjustment: uint,
    last-update: uint
  }
)

;; Claim validation evidence
(define-map claim-evidence
  uint ;; claim-id
  {
    sensor-data-hash: (string-ascii 64),
    veterinary-report: (string-ascii 64),
    photo-evidence: (string-ascii 64),
    witness-statements: (string-ascii 64),
    autopsy-report: (string-ascii 64),
    validation-score: uint,
    submitted-by: principal,
    submission-timestamp: uint
  }
)

;; Insurance fund management
(define-map fund-balances
  (string-ascii 32) ;; fund-type
  {
    balance: uint,
    reserved: uint,
    last-update: uint
  }
)

;; Authorized claim processors
(define-map authorized-processors principal bool)

;; Fraud detection flags
(define-map fraud-indicators
  uint ;; claim-id
  {
    suspicious-patterns: (list 10 uint),
    risk-score: uint,
    auto-flagged: bool,
    investigation-required: bool,
    notes: (string-ascii 256)
  }
)

;; Private Functions

;; Calculate premium amount based on coverage and risk factors
(define-private (calculate-premium 
    (coverage-amount uint)
    (animal-id uint)
    (region-id uint)
    (coverage-types (list 5 uint))
  )
  (let (
    (base-premium (/ (* coverage-amount BASE_PREMIUM_RATE) u10000))
    (risk-multiplier (get-combined-risk-multiplier animal-id region-id))
    (coverage-multiplier (calculate-coverage-type-multiplier coverage-types))
  )
    (let (
      (calculated-premium (/ (* base-premium risk-multiplier coverage-multiplier) u10000))
    )
      (if (> calculated-premium MINIMUM_PREMIUM)
        calculated-premium
        MINIMUM_PREMIUM
      )
    )
  )
)

;; Get combined risk multiplier
(define-private (get-combined-risk-multiplier (animal-id uint) (region-id uint))
  ;; Simplified risk calculation - would integrate with other contracts
  (+ u10000 ;; base 100%
     (get-animal-health-risk-factor animal-id)
     (get-regional-risk-factor region-id)
  )
)

;; Get animal health risk factor
(define-private (get-animal-health-risk-factor (animal-id uint))
  ;; Would call animal-health-monitor contract
  u500 ;; 5% additional risk as example
)

;; Get regional risk factor
(define-private (get-regional-risk-factor (region-id uint))
  ;; Would call environmental-risk-oracle contract
  u1000 ;; 10% additional risk as example
)

;; Calculate coverage type multiplier
(define-private (calculate-coverage-type-multiplier (coverage-types (list 5 uint)))
  (fold sum-coverage-multipliers coverage-types u10000)
)

;; Sum coverage multipliers
(define-private (sum-coverage-multipliers (coverage-type uint) (total uint))
  (+ total (get-coverage-type-factor coverage-type))
)

;; Get coverage type risk factor
(define-private (get-coverage-type-factor (coverage-type uint))
  (if (is-eq coverage-type COVERAGE_MORTALITY)
    u500 ;; 5% additional
    (if (is-eq coverage-type COVERAGE_ACCIDENT)
      u300 ;; 3% additional
      (if (is-eq coverage-type COVERAGE_DISEASE)
        u800 ;; 8% additional
        (if (is-eq coverage-type COVERAGE_THEFT)
          u200 ;; 2% additional
          u1000 ;; 10% for natural disasters
        )
      )
    )
  )
)

;; Validate claim automatically
(define-private (validate-claim-automatically (claim-id uint))
  (let (
    (claim-data (unwrap-panic (map-get? mortality-claims claim-id)))
    (policy-data (unwrap-panic (map-get? insurance-policies (get policy-id claim-data))))
  )
    (and 
      ;; Policy is active
      (is-eq (get status policy-data) POLICY_ACTIVE)
      ;; Claim amount is within coverage
      (<= (get claim-amount claim-data) (get coverage-amount policy-data))
      ;; Incident date is within policy period
      (and (>= (get incident-date claim-data) (get policy-start policy-data))
           (<= (get incident-date claim-data) (get policy-end policy-data)))
      ;; Veterinary verification exists
      (get vet-verification claim-data)
      ;; Amount is below auto-approval threshold
      (<= (get claim-amount claim-data) (var-get auto-approval-threshold))
    )
  )
)

;; Calculate payout amount after deductible
(define-private (calculate-payout-amount (claim-id uint))
  (let (
    (claim-data (unwrap-panic (map-get? mortality-claims claim-id)))
    (policy-data (unwrap-panic (map-get? insurance-policies (get policy-id claim-data))))
    (claim-amount (get claim-amount claim-data))
    (deductible (get deductible policy-data))
  )
    (if (> claim-amount deductible)
      (- claim-amount deductible)
      u0
    )
  )
)

;; Detect potential fraud
(define-private (detect-fraud-patterns (claim-id uint))
  (let (
    (claim-data (unwrap-panic (map-get? mortality-claims claim-id)))
    (policy-data (unwrap-panic (map-get? insurance-policies (get policy-id claim-data))))
  )
    ;; Simplified fraud detection
    (or 
      ;; Claim submitted too soon after policy start
      (< (- (get incident-date claim-data) (get policy-start policy-data)) u144)
      ;; Claim amount is exactly coverage amount (suspicious)
      (is-eq (get claim-amount claim-data) (get coverage-amount policy-data))
      ;; Multiple claims from same claimant recently
      (> (count-recent-claims-by-claimant (get claimant claim-data)) u2)
    )
  )
)

;; Count recent claims by claimant (simplified)
(define-private (count-recent-claims-by-claimant (claimant principal))
  ;; Would implement proper counting logic
  u1
)

;; Public Functions

;; Create new insurance policy
(define-public (create-policy
    (animal-id uint)
    (coverage-amount uint)
    (coverage-types (list 5 uint))
    (policy-duration uint)
    (region-id uint)
    (deductible uint)
  )
  (let (
    (policy-id (var-get next-policy-id))
    (premium (calculate-premium coverage-amount animal-id region-id coverage-types))
  )
    (if (and 
        (not (var-get contract-paused))
        (<= coverage-amount MAXIMUM_COVERAGE)
        (> coverage-amount u0)
      )
      (begin
        ;; Collect initial premium
        (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
        
        ;; Create policy record
        (map-set insurance-policies policy-id {
          animal-id: animal-id,
          policyholder: tx-sender,
          coverage-amount: coverage-amount,
          premium-amount: premium,
          coverage-types: coverage-types,
          policy-start: stacks-block-height,
          policy-end: (+ stacks-block-height policy-duration),
          premium-frequency: u4320, ;; ~30 days
          last-premium-payment: stacks-block-height,
          status: POLICY_ACTIVE,
          deductible: deductible,
          region-id: region-id
        })
        
        ;; Record premium payment
        (map-set premium-payments { policy-id: policy-id, payment-id: u1 } {
          amount: premium,
          payment-date: stacks-block-height,
          period-covered: u4320,
          late-fee: u0,
          payment-method: "STX"
        })
        
        (var-set next-policy-id (+ policy-id u1))
        (var-set total-premiums-collected (+ (var-get total-premiums-collected) premium))
        (ok policy-id)
      )
      ERR_INVALID_DATA
    )
  )
)

;; Submit mortality claim
(define-public (submit-claim
    (policy-id uint)
    (animal-id uint)
    (claim-amount uint)
    (incident-date uint)
    (claim-type uint)
    (cause-of-death (string-ascii 64))
    (evidence-hash (string-ascii 64))
  )
  (let (
    (claim-id (var-get next-claim-id))
    (policy-data (map-get? insurance-policies policy-id))
  )
    (if (and 
        (is-some policy-data)
        (is-eq (get policyholder (unwrap-panic policy-data)) tx-sender)
        (is-eq (get status (unwrap-panic policy-data)) POLICY_ACTIVE)
        (> claim-amount u0)
      )
      (begin
        ;; Create claim record
        (map-set mortality-claims claim-id {
          policy-id: policy-id,
          animal-id: animal-id,
          claimant: tx-sender,
          claim-amount: claim-amount,
          incident-date: incident-date,
          submission-date: stacks-block-height,
          claim-type: claim-type,
          cause-of-death: cause-of-death,
          status: CLAIM_PENDING,
          evidence-hash: evidence-hash,
          vet-verification: false,
          auto-approved: false,
          payout-amount: u0,
          processing-notes: ""
        })
        
        ;; Check for fraud patterns
        (if (detect-fraud-patterns claim-id)
          (map-set fraud-indicators claim-id {
            suspicious-patterns: (list u1 u2),
            risk-score: u75,
            auto-flagged: true,
            investigation-required: true,
            notes: "Automated fraud detection flagged this claim"
          })
          true
        )
        
        (var-set next-claim-id (+ claim-id u1))
        (ok claim-id)
      )
      ERR_UNAUTHORIZED
    )
  )
)

;; Process claim (automated or manual)
(define-public (process-claim (claim-id uint) (manual-approval bool))
  (let (
    (claim-data (map-get? mortality-claims claim-id))
    (can-auto-approve (if manual-approval false (validate-claim-automatically claim-id)))
  )
    (if (and 
        (is-some claim-data)
        (or 
          (is-eq tx-sender CONTRACT_OWNER)
          (default-to false (map-get? authorized-processors tx-sender))
        )
      )
      (let (
        (claim-info (unwrap-panic claim-data))
        (payout-amount (calculate-payout-amount claim-id))
      )
        (if (or can-auto-approve manual-approval)
          (begin
            ;; Approve and pay claim
            (try! (as-contract (stx-transfer? payout-amount tx-sender (get claimant claim-info))))
            
            ;; Update claim status
            (map-set mortality-claims claim-id 
              (merge claim-info {
                status: CLAIM_PAID,
                auto-approved: can-auto-approve,
                payout-amount: payout-amount,
                processing-notes: "Claim processed and paid"
              })
            )
            
            (var-set total-claims-paid (+ (var-get total-claims-paid) payout-amount))
            (ok payout-amount)
          )
          (begin
            ;; Mark for manual review
            (map-set mortality-claims claim-id 
              (merge claim-info {
                status: CLAIM_UNDER_REVIEW,
                processing-notes: "Requires manual review"
              })
            )
            (ok u0)
          )
        )
      )
      ERR_UNAUTHORIZED
    )
  )
)

;; Pay premium for existing policy
(define-public (pay-premium (policy-id uint))
  (let (
    (policy-data (map-get? insurance-policies policy-id))
  )
    (if (and 
        (is-some policy-data)
        (is-eq (get policyholder (unwrap-panic policy-data)) tx-sender)
        (is-eq (get status (unwrap-panic policy-data)) POLICY_ACTIVE)
      )
      (let (
        (policy-info (unwrap-panic policy-data))
        (premium-amount (get premium-amount policy-info))
      )
        ;; Transfer premium
        (try! (stx-transfer? premium-amount tx-sender (as-contract tx-sender)))
        
        ;; Update policy
        (map-set insurance-policies policy-id 
          (merge policy-info {
            last-premium-payment: stacks-block-height
          })
        )
        
        (var-set total-premiums-collected (+ (var-get total-premiums-collected) premium-amount))
        (ok true)
      )
      ERR_UNAUTHORIZED
    )
  )
)

;; Verify claim with veterinary signature
(define-public (verify-claim-veterinary (claim-id uint) (vet-signature (string-ascii 128)))
  (let (
    (claim-data (map-get? mortality-claims claim-id))
  )
    (if (and 
        (is-some claim-data)
        ;; Would verify vet is registered in animal-health-monitor contract
        (> (len vet-signature) u10)
      )
      (begin
        (map-set mortality-claims claim-id 
          (merge (unwrap-panic claim-data) {
            vet-verification: true,
            processing-notes: "Veterinary verification completed"
          })
        )
        (ok true)
      )
      ERR_UNAUTHORIZED
    )
  )
)

;; Cancel policy
(define-public (cancel-policy (policy-id uint))
  (let (
    (policy-data (map-get? insurance-policies policy-id))
  )
    (if (and 
        (is-some policy-data)
        (is-eq (get policyholder (unwrap-panic policy-data)) tx-sender)
      )
      (begin
        (map-set insurance-policies policy-id 
          (merge (unwrap-panic policy-data) {
            status: POLICY_CANCELLED
          })
        )
        (ok true)
      )
      ERR_UNAUTHORIZED
    )
  )
)

;; Read-only Functions

;; Get policy information
(define-read-only (get-policy (policy-id uint))
  (map-get? insurance-policies policy-id)
)

;; Get claim information
(define-read-only (get-claim (claim-id uint))
  (map-get? mortality-claims claim-id)
)

;; Get premium amount for coverage
(define-read-only (get-premium-quote 
    (coverage-amount uint)
    (animal-id uint)
    (region-id uint)
    (coverage-types (list 5 uint))
  )
  (ok (calculate-premium coverage-amount animal-id region-id coverage-types))
)

;; Check policy status
(define-read-only (is-policy-active (policy-id uint))
  (match (map-get? insurance-policies policy-id)
    policy-data (is-eq (get status policy-data) POLICY_ACTIVE)
    false
  )
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-policies: (- (var-get next-policy-id) u1),
    total-claims: (- (var-get next-claim-id) u1),
    total-premiums-collected: (var-get total-premiums-collected),
    total-claims-paid: (var-get total-claims-paid),
    contract-balance: (stx-get-balance (as-contract tx-sender))
  }
)

;; Administrative Functions

;; Add authorized claim processor
(define-public (add-claim-processor (processor principal))
  (if (is-eq tx-sender CONTRACT_OWNER)
    (begin
      (map-set authorized-processors processor true)
      (ok true)
    )
    ERR_UNAUTHORIZED
  )
)

;; Update auto-approval threshold
(define-public (update-auto-approval-threshold (new-threshold uint))
  (if (is-eq tx-sender CONTRACT_OWNER)
    (begin
      (var-set auto-approval-threshold new-threshold)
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

;; Withdraw funds (emergency only)
(define-public (emergency-withdraw (amount uint) (recipient principal))
  (if (is-eq tx-sender CONTRACT_OWNER)
    (begin
      (try! (as-contract (stx-transfer? amount tx-sender recipient)))
      (ok true)
    )
    ERR_UNAUTHORIZED
  )
)

