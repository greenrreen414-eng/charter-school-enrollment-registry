;; title: charter_school_enrollment_registry
;; version: 1.0.0
;; summary: Smart contract for Charter School Enrollment Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-INVALID-INPUT u400)
(define-constant ERR-ALREADY-ENROLLED u409)
(define-constant CONTRACT-OWNER tx-sender)

(define-data-var total-students uint u0)
(define-data-var total-schools uint u0)
(define-data-var registry-active bool true)

(define-map students
  { student-id: (string-ascii 32) }
  { name: (string-ascii 64), school-id: (string-ascii 32), grade: uint, enrollment-date: uint, status: (string-ascii 16) }
)

(define-map schools
  { school-id: (string-ascii 32) }
  { name: (string-ascii 64), principal: principal, capacity: uint, enrolled-count: uint, location: (string-ascii 128) }
)

(define-map enrollments
  { student-id: (string-ascii 32), school-id: (string-ascii 32) }
  { enrolled: bool, date-enrolled: uint, date-completed: (optional uint) }
)

(define-read-only (get-student (student-id (string-ascii 32)))
  (map-get? students { student-id: student-id })
)

(define-read-only (get-school (school-id (string-ascii 32)))
  (map-get? schools { school-id: school-id })
)

(define-read-only (get-enrollment-status (student-id (string-ascii 32)) (school-id (string-ascii 32)))
  (map-get? enrollments { student-id: student-id, school-id: school-id })
)

(define-public (register-school (school-id (string-ascii 32)) (name (string-ascii 64)) (school-principal principal) (capacity uint) (location (string-ascii 128)))
  (begin
    (asserts! (var-get registry-active) (err ERR-UNAUTHORIZED))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (asserts! (is-none (map-get? schools { school-id: school-id })) (err ERR-ALREADY-ENROLLED))
    (map-set schools { school-id: school-id } { name: name, principal: school-principal, capacity: capacity, enrolled-count: u0, location: location })
    (var-set total-schools (+ (var-get total-schools) u1))
    (ok true)
  )
)

(define-public (enroll-student (student-id (string-ascii 32)) (name (string-ascii 64)) (school-id (string-ascii 32)) (grade uint))
  (let ((school (map-get? schools { school-id: school-id })))
    (begin
      (asserts! (var-get registry-active) (err ERR-UNAUTHORIZED))
      (asserts! (is-some school) (err ERR-NOT-FOUND))
      (asserts! (is-none (map-get? students { student-id: student-id })) (err ERR-ALREADY-ENROLLED))
      (asserts! (> u13 grade) (err ERR-INVALID-INPUT))
      (map-set students { student-id: student-id } { name: name, school-id: school-id, grade: grade, enrollment-date: burn-block-height, status: "active" })
      (map-set enrollments { student-id: student-id, school-id: school-id } { enrolled: true, date-enrolled: burn-block-height, date-completed: none })
      (var-set total-students (+ (var-get total-students) u1))
      (ok true)
    )
  )
)

(define-public (withdraw-student (student-id (string-ascii 32)) (school-id (string-ascii 32)))
  (let ((student (map-get? students { student-id: student-id })))
    (begin
      (asserts! (is-some student) (err ERR-NOT-FOUND))
      (let ((student-data (unwrap! student (err ERR-NOT-FOUND))))
        (begin
          (map-set students { student-id: student-id } (merge student-data { status: "withdrawn" }))
          (map-set enrollments { student-id: student-id, school-id: school-id } { enrolled: false, date-enrolled: (get enrollment-date student-data), date-completed: (some burn-block-height) })
          (ok true)
        )
      )
    )
  )
)

(define-public (update-school-enrollment-count (school-id (string-ascii 32)) (new-count uint))
  (let ((school (map-get? schools { school-id: school-id })))
    (begin
      (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
      (asserts! (is-some school) (err ERR-NOT-FOUND))
      (let ((school-data (unwrap! school (err ERR-NOT-FOUND))))
        (begin
          (map-set schools { school-id: school-id } (merge school-data { enrolled-count: new-count }))
          (ok true)
        )
      )
    )
  )
)

(define-public (toggle-registry (active bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (var-set registry-active active)
    (ok active)
  )
)
