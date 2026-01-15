;; title: EventGov
;; version: 1.0.0
;; summary: Collaborative voting contract for community event organization
;; description: Enables participatory preference aggregation and event fund pooling
;;              for community-driven venue selection and event planning

;; ========================================
;; CONSTANTS
;; ========================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-EVENT-NOT-FOUND (err u101))
(define-constant ERR-VENUE-NOT-FOUND (err u102))
(define-constant ERR-ALREADY-VOTED (err u103))
(define-constant ERR-EVENT-NOT-ACTIVE (err u104))
(define-constant ERR-VOTING-CLOSED (err u105))
(define-constant ERR-INVALID-AMOUNT (err u106))
(define-constant ERR-INSUFFICIENT-FUNDS (err u107))
(define-constant ERR-EVENT-NOT-FINALIZED (err u108))
(define-constant ERR-ALREADY-CLAIMED (err u109))
(define-constant ERR-NO-CONTRIBUTION (err u110))
(define-constant ERR-INVALID-STATUS (err u111))
(define-constant ERR-MAX-VENUES-REACHED (err u112))

;; Event status constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-VOTING-CLOSED u2)
(define-constant STATUS-FINALIZED u3)
(define-constant STATUS-CANCELLED u4)

;; Configuration
(define-constant MAX-VENUES-PER-EVENT u10)
(define-constant CONTRACT-OWNER tx-sender)

;; ========================================
;; DATA VARIABLES
;; ========================================

;; Counter for unique event IDs
(define-data-var event-id-nonce uint u0)

;; ========================================
;; DATA MAPS
;; ========================================

;; Store event details
(define-map events
    { event-id: uint }
    {
        organizer: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        status: uint,
        voting-deadline: uint,
        total-funds: uint,
        venue-count: uint,
        winning-venue-id: uint,
        created-at: uint
    }
)

;; Store venue options for each event
(define-map venues
    { event-id: uint, venue-id: uint }
    {
        name: (string-ascii 100),
        location: (string-ascii 200),
        estimated-cost: uint,
        votes: uint,
        proposer: principal
    }
)

;; Track user votes per event
(define-map user-votes
    { event-id: uint, voter: principal }
    { venue-id: uint, vote-weight: uint }
)

;; Track user contributions per event
(define-map contributions
    { event-id: uint, contributor: principal }
    { amount: uint, claimed: bool }
)

;; Track total contributions per event for refund calculations
(define-map event-contributors
    { event-id: uint }
    { contributor-count: uint }
)

;; ========================================
;; PRIVATE FUNCTIONS
;; ========================================

;; Generate next event ID
(define-private (get-next-event-id)
    (let ((current-id (var-get event-id-nonce)))
        (var-set event-id-nonce (+ current-id u1))
        current-id
    )
)

;; Check if caller is event organizer
(define-private (is-organizer (event-id uint) (caller principal))
    (match (map-get? events { event-id: event-id })
        event (is-eq (get organizer event) caller)
        false
    )
)

;; ========================================
;; PUBLIC FUNCTIONS
;; ========================================

;; Create a new event
(define-public (create-event
    (title (string-ascii 100))
    (description (string-ascii 500))
    (voting-deadline uint))
    (let
        (
            (new-event-id (get-next-event-id))
        )
        (map-set events
            { event-id: new-event-id }
            {
                organizer: tx-sender,
                title: title,
                description: description,
                status: STATUS-ACTIVE,
                voting-deadline: voting-deadline,
                total-funds: u0,
                venue-count: u0,
                winning-venue-id: u0,
                created-at: stacks-block-height
            }
        )
        (map-set event-contributors
            { event-id: new-event-id }
            { contributor-count: u0 }
        )
        (ok new-event-id)
    )
)

;; Add a venue option to an event
(define-public (add-venue
    (event-id uint)
    (name (string-ascii 100))
    (location (string-ascii 200))
    (estimated-cost uint))
    (let
        (
            (event (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
            (current-venue-count (get venue-count event))
        )
        ;; Check event is active
        (asserts! (is-eq (get status event) STATUS-ACTIVE) ERR-EVENT-NOT-ACTIVE)
        ;; Check max venues not reached
        (asserts! (< current-venue-count MAX-VENUES-PER-EVENT) ERR-MAX-VENUES-REACHED)

        ;; Add venue
        (map-set venues
            { event-id: event-id, venue-id: current-venue-count }
            {
                name: name,
                location: location,
                estimated-cost: estimated-cost,
                votes: u0,
                proposer: tx-sender
            }
        )
        ;; Update venue count
        (map-set events
            { event-id: event-id }
            (merge event { venue-count: (+ current-venue-count u1) })
        )
        (ok current-venue-count)
    )
)

;; Vote for a venue with optional contribution
(define-public (vote-for-venue (event-id uint) (venue-id uint))
    (let
        (
            (event (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
            (venue (unwrap! (map-get? venues { event-id: event-id, venue-id: venue-id }) ERR-VENUE-NOT-FOUND))
            (existing-vote (map-get? user-votes { event-id: event-id, voter: tx-sender }))
            (contribution-data (default-to { amount: u0, claimed: false }
                (map-get? contributions { event-id: event-id, contributor: tx-sender })))
            (vote-weight (+ u1 (/ (get amount contribution-data) u1000000))) ;; 1 base vote + 1 per STX contributed
        )
        ;; Check event is active
        (asserts! (is-eq (get status event) STATUS-ACTIVE) ERR-EVENT-NOT-ACTIVE)
        ;; Check voting deadline not passed
        (asserts! (< stacks-block-height (get voting-deadline event)) ERR-VOTING-CLOSED)
        ;; Check user hasn't already voted
        (asserts! (is-none existing-vote) ERR-ALREADY-VOTED)

        ;; Record vote
        (map-set user-votes
            { event-id: event-id, voter: tx-sender }
            { venue-id: venue-id, vote-weight: vote-weight }
        )
        ;; Update venue vote count
        (map-set venues
            { event-id: event-id, venue-id: venue-id }
            (merge venue { votes: (+ (get votes venue) vote-weight) })
        )
        (ok true)
    )
)

;; Contribute funds to an event
(define-public (contribute-to-event (event-id uint) (amount uint))
    (let
        (
            (event (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
            (existing-contribution (default-to { amount: u0, claimed: false }
                (map-get? contributions { event-id: event-id, contributor: tx-sender })))
            (contributor-data (default-to { contributor-count: u0 }
                (map-get? event-contributors { event-id: event-id })))
            (is-new-contributor (is-eq (get amount existing-contribution) u0))
        )
        ;; Check amount is valid
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        ;; Check event is active or voting closed (can still contribute until finalized)
        (asserts! (or (is-eq (get status event) STATUS-ACTIVE)
                      (is-eq (get status event) STATUS-VOTING-CLOSED)) ERR-EVENT-NOT-ACTIVE)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Update contribution record
        (map-set contributions
            { event-id: event-id, contributor: tx-sender }
            { amount: (+ (get amount existing-contribution) amount), claimed: false }
        )
        ;; Update event total funds
        (map-set events
            { event-id: event-id }
            (merge event { total-funds: (+ (get total-funds event) amount) })
        )
        ;; Update contributor count if new
        (if is-new-contributor
            (map-set event-contributors
                { event-id: event-id }
                { contributor-count: (+ (get contributor-count contributor-data) u1) }
            )
            true
        )
        (ok true)
    )
)

;; Close voting (organizer only)
(define-public (close-voting (event-id uint))
    (let
        (
            (event (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
        )
        ;; Check caller is organizer
        (asserts! (is-organizer event-id tx-sender) ERR-NOT-AUTHORIZED)
        ;; Check event is active
        (asserts! (is-eq (get status event) STATUS-ACTIVE) ERR-INVALID-STATUS)

        ;; Update status
        (map-set events
            { event-id: event-id }
            (merge event { status: STATUS-VOTING-CLOSED })
        )
        (ok true)
    )
)

;; Finalize event and declare winner (organizer only)
(define-public (finalize-event (event-id uint) (winning-venue-id uint))
    (let
        (
            (event (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
            (venue (unwrap! (map-get? venues { event-id: event-id, venue-id: winning-venue-id }) ERR-VENUE-NOT-FOUND))
        )
        ;; Check caller is organizer
        (asserts! (is-organizer event-id tx-sender) ERR-NOT-AUTHORIZED)
        ;; Check event voting is closed
        (asserts! (is-eq (get status event) STATUS-VOTING-CLOSED) ERR-INVALID-STATUS)

        ;; Update event with winner
        (map-set events
            { event-id: event-id }
            (merge event {
                status: STATUS-FINALIZED,
                winning-venue-id: winning-venue-id
            })
        )
        (ok true)
    )
)

;; Cancel event (organizer only) - allows refunds
(define-public (cancel-event (event-id uint))
    (let
        (
            (event (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
        )
        ;; Check caller is organizer
        (asserts! (is-organizer event-id tx-sender) ERR-NOT-AUTHORIZED)
        ;; Check event is not already finalized
        (asserts! (not (is-eq (get status event) STATUS-FINALIZED)) ERR-INVALID-STATUS)

        ;; Update status to cancelled
        (map-set events
            { event-id: event-id }
            (merge event { status: STATUS-CANCELLED })
        )
        (ok true)
    )
)

;; Claim refund for cancelled event
(define-public (claim-refund (event-id uint))
    (let
        (
            (event (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
            (contribution (unwrap! (map-get? contributions { event-id: event-id, contributor: tx-sender }) ERR-NO-CONTRIBUTION))
            (refund-amount (get amount contribution))
        )
        ;; Check event is cancelled
        (asserts! (is-eq (get status event) STATUS-CANCELLED) ERR-INVALID-STATUS)
        ;; Check contribution exists and not claimed
        (asserts! (> refund-amount u0) ERR-NO-CONTRIBUTION)
        (asserts! (not (get claimed contribution)) ERR-ALREADY-CLAIMED)

        ;; Mark as claimed
        (map-set contributions
            { event-id: event-id, contributor: tx-sender }
            { amount: refund-amount, claimed: true }
        )
        ;; Transfer refund
        (try! (as-contract (stx-transfer? refund-amount tx-sender (get contributor { contributor: tx-sender, event-id: event-id }))))
        (ok refund-amount)
    )
)

;; Withdraw funds for finalized event (organizer only)
(define-public (withdraw-event-funds (event-id uint))
    (let
        (
            (event (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
            (withdraw-amount (get total-funds event))
        )
        ;; Check caller is organizer
        (asserts! (is-organizer event-id tx-sender) ERR-NOT-AUTHORIZED)
        ;; Check event is finalized
        (asserts! (is-eq (get status event) STATUS-FINALIZED) ERR-EVENT-NOT-FINALIZED)
        ;; Check there are funds to withdraw
        (asserts! (> withdraw-amount u0) ERR-INSUFFICIENT-FUNDS)

        ;; Update event funds to zero
        (map-set events
            { event-id: event-id }
            (merge event { total-funds: u0 })
        )
        ;; Transfer funds to organizer
        (try! (as-contract (stx-transfer? withdraw-amount tx-sender (get organizer event))))
        (ok withdraw-amount)
    )
)

;; ========================================
;; READ-ONLY FUNCTIONS
;; ========================================

;; Get event details
(define-read-only (get-event (event-id uint))
    (map-get? events { event-id: event-id })
)

;; Get venue details
(define-read-only (get-venue (event-id uint) (venue-id uint))
    (map-get? venues { event-id: event-id, venue-id: venue-id })
)

;; Get user's vote for an event
(define-read-only (get-user-vote (event-id uint) (voter principal))
    (map-get? user-votes { event-id: event-id, voter: voter })
)

;; Get user's contribution to an event
(define-read-only (get-contribution (event-id uint) (contributor principal))
    (map-get? contributions { event-id: event-id, contributor: contributor })
)

;; Get total event count
(define-read-only (get-event-count)
    (var-get event-id-nonce)
)

;; Check if user has voted
(define-read-only (has-voted (event-id uint) (voter principal))
    (is-some (map-get? user-votes { event-id: event-id, voter: voter }))
)

;; Get event status as string representation
(define-read-only (get-status-name (status uint))
    (if (is-eq status STATUS-ACTIVE)
        "active"
        (if (is-eq status STATUS-VOTING-CLOSED)
            "voting-closed"
            (if (is-eq status STATUS-FINALIZED)
                "finalized"
                (if (is-eq status STATUS-CANCELLED)
                    "cancelled"
                    "unknown"
                )
            )
        )
    )
)

;; Get winning venue for finalized event
(define-read-only (get-winning-venue (event-id uint))
    (let
        (
            (event (unwrap! (map-get? events { event-id: event-id }) none))
        )
        (if (is-eq (get status event) STATUS-FINALIZED)
            (map-get? venues { event-id: event-id, venue-id: (get winning-venue-id event) })
            none
        )
    )
)

;; Calculate vote weight for a potential voter
(define-read-only (calculate-vote-weight (event-id uint) (voter principal))
    (let
        (
            (contribution-data (default-to { amount: u0, claimed: false }
                (map-get? contributions { event-id: event-id, contributor: voter })))
        )
        (+ u1 (/ (get amount contribution-data) u1000000))
    )
)
