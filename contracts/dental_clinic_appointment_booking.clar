;; title: dental_clinic_appointment_booking
;; version: 1.0.0
;; summary: Smart contract for Dental Clinic Appointment Booking

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-INVALID-TIME u400)
(define-constant ERR-SLOT-TAKEN u409)
(define-constant ERR-INVALID-DENTIST u422)

(define-data-var next-appointment-id uint u0)
(define-data-var clinic-owner principal tx-sender)

(define-map appointments
  { appointment-id: uint }
  {
    patient: principal,
    dentist: principal,
    appointment-time: uint,
    status: (string-ascii 20),
    created-at: uint,
    service-type: (string-ascii 50)
  }
)

(define-map time-slots
  { dentist: principal, slot-time: uint }
  { available: bool }
)

(define-map dentists
  { dentist-address: principal }
  { name: (string-ascii 100), is-active: bool }
)

(define-map patient-history
  { patient: principal }
  { total-appointments: uint, last-visit: uint }
)

(define-private (is-clinic-owner)
  (is-eq tx-sender (var-get clinic-owner))
)

(define-private (is-valid-dentist (dentist principal))
  (match (map-get? dentists { dentist-address: dentist })
    dentist-info (get is-active dentist-info)
    false
  )
)

(define-public (register-dentist (dentist principal) (name (string-ascii 100)))
  (if (is-clinic-owner)
    (begin
      (map-set dentists { dentist-address: dentist } { name: name, is-active: true })
      (ok true)
    )
    (err ERR-UNAUTHORIZED)
  )
)

(define-public (book-appointment (dentist principal) (slot-time uint) (service (string-ascii 50)))
  (if (< slot-time burn-block-height)
    (err ERR-INVALID-TIME)
    (if (not (is-valid-dentist dentist))
      (err ERR-INVALID-DENTIST)
      (begin
        (let ((new-id (var-get next-appointment-id)))
          (map-set appointments
            { appointment-id: new-id }
            {
              patient: tx-sender,
              dentist: dentist,
              appointment-time: slot-time,
              status: "scheduled",
              created-at: burn-block-height,
              service-type: service
            }
          )
          (map-set time-slots
            { dentist: dentist, slot-time: slot-time }
            { available: false }
          )
          (var-set next-appointment-id (+ new-id u1))
          (ok new-id)
        )
      )
    )
  )
)

(define-public (cancel-appointment (appointment-id uint))
  (match (map-get? appointments { appointment-id: appointment-id })
    appointment (if (is-eq tx-sender (get patient appointment))
      (begin
        (map-set appointments
          { appointment-id: appointment-id }
          (merge appointment { status: "cancelled" })
        )
        (ok true)
      )
      (err ERR-UNAUTHORIZED)
    )
    (err ERR-NOT-FOUND)
  )
)

(define-public (mark-appointment-complete (appointment-id uint))
  (match (map-get? appointments { appointment-id: appointment-id })
    appointment (if (is-eq tx-sender (get dentist appointment))
      (begin
        (map-set appointments
          { appointment-id: appointment-id }
          (merge appointment { status: "completed" })
        )
        (ok true)
      )
      (err ERR-UNAUTHORIZED)
    )
    (err ERR-NOT-FOUND)
  )
)

(define-read-only (get-appointment (appointment-id uint))
  (map-get? appointments { appointment-id: appointment-id })
)

(define-read-only (get-dentist-info (dentist principal))
  (map-get? dentists { dentist-address: dentist })
)

(define-read-only (get-next-appointment-id)
  (var-get next-appointment-id)
)
