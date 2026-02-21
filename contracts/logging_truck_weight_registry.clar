;; title: logging_truck_weight_registry
;; version: 1.0.0
;; summary: Smart contract for Logging Truck Weight Registry

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-INVALID-WEIGHT u100)
(define-constant ERR-ALREADY-EXISTS u102)
(define-constant MAX-TRUCK-ID u10000)

(define-data-var total-registrations uint u0)
(define-data-var weight-threshold uint u50000)

(define-map trucks
  { truck-id: uint }
  {
    owner: principal,
    license-plate: (string-ascii 20),
    gross-weight: uint,
    tare-weight: uint,
    net-weight: uint,
    registered-at: uint,
    last-weighed: uint
  }
)

(define-map weight-history
  { truck-id: uint, weight-id: uint }
  {
    gross-weight: uint,
    net-weight: uint,
    recorded-at: uint,
    location: (string-ascii 50)
  }
)

(define-map weight-counts
  { truck-id: uint }
  { count: uint }
)

(define-public (register-truck (truck-id uint) (license-plate (string-ascii 20)) (tare-weight uint))
  (begin
    (asserts! (< truck-id MAX-TRUCK-ID) (err ERR-INVALID-WEIGHT))
    (asserts! (is-none (map-get? trucks { truck-id: truck-id })) (err ERR-ALREADY-EXISTS))
    (map-set trucks
      { truck-id: truck-id }
      {
        owner: tx-sender,
        license-plate: license-plate,
        gross-weight: u0,
        tare-weight: tare-weight,
        net-weight: u0,
        registered-at: burn-block-height,
        last-weighed: u0
      }
    )
    (map-set weight-counts { truck-id: truck-id } { count: u0 })
    (var-set total-registrations (+ (var-get total-registrations) u1))
    (ok truck-id)
  )
)

(define-public (record-weight (truck-id uint) (gross-weight uint) (location (string-ascii 50)))
  (let
    (
      (truck (map-get? trucks { truck-id: truck-id }))
      (weight-id (+ (default-to u0 (get count (map-get? weight-counts { truck-id: truck-id }))) u1))
      (net-weight (- gross-weight (get tare-weight (unwrap! truck (err ERR-NOT-FOUND)))))
    )
    (asserts! (is-some truck) (err ERR-NOT-FOUND))
    (asserts! (> gross-weight u0) (err ERR-INVALID-WEIGHT))
    (asserts! (>= gross-weight (get tare-weight (unwrap! truck (err ERR-NOT-FOUND)))) (err ERR-INVALID-WEIGHT))
    (map-set weight-history
      { truck-id: truck-id, weight-id: weight-id }
      {
        gross-weight: gross-weight,
        net-weight: net-weight,
        recorded-at: burn-block-height,
        location: location
      }
    )
    (map-set trucks
      { truck-id: truck-id }
      (merge (unwrap! truck (err ERR-NOT-FOUND))
        { gross-weight: gross-weight, net-weight: net-weight, last-weighed: burn-block-height }
      )
    )
    (map-set weight-counts { truck-id: truck-id } { count: weight-id })
    (ok { weight-id: weight-id, net-weight: net-weight })
  )
)

(define-public (update-weight-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (var-set weight-threshold new-threshold)
    (ok new-threshold)
  )
)

(define-read-only (get-truck-info (truck-id uint))
  (map-get? trucks { truck-id: truck-id })
)

(define-read-only (get-weight-record (truck-id uint) (weight-id uint))
  (map-get? weight-history { truck-id: truck-id, weight-id: weight-id })
)

(define-read-only (get-total-registrations)
  (ok (var-get total-registrations))
)

(define-read-only (is-overweight (truck-id uint))
  (let
    (
      (truck (map-get? trucks { truck-id: truck-id }))
    )
    (if (is-some truck)
      (ok (>= (get net-weight (unwrap! truck (err ERR-NOT-FOUND))) (var-get weight-threshold)))
      (err ERR-NOT-FOUND)
    )
  )
)
