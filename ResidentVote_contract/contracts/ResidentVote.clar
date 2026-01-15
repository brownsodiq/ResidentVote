;; title: ResidentVote
;; version: 1.0.0
;; summary: Community-driven voting protocol for local improvement projects
;; description: A decentralized voting system enabling residents to submit proposals
;;              for local improvements, vote with escrowed funds, and disburse treasury
;;              funds to approved projects.

;; =====================
;; CONSTANTS
;; =====================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u101))
(define-constant ERR-PROPOSAL-EXPIRED (err u102))
(define-constant ERR-PROPOSAL-NOT-ACTIVE (err u103))
(define-constant ERR-ALREADY-VOTED (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS (err u105))
(define-constant ERR-INVALID-AMOUNT (err u106))
(define-constant ERR-PROPOSAL-STILL-ACTIVE (err u107))
(define-constant ERR-ALREADY-EXECUTED (err u108))
(define-constant ERR-QUORUM-NOT-MET (err u109))
(define-constant ERR-ESCROW-NOT-FOUND (err u110))
(define-constant ERR-CANNOT-WITHDRAW (err u111))
(define-constant ERR-INVALID-DURATION (err u112))
(define-constant ERR-TREASURY-INSUFFICIENT (err u113))

;; Protocol constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-PROPOSAL-DURATION u144) ;; ~1 day in blocks
(define-constant MAX-PROPOSAL-DURATION u4320) ;; ~30 days in blocks
(define-constant MIN-VOTE-AMOUNT u1000000) ;; 1 STX minimum vote escrow
(define-constant QUORUM-PERCENTAGE u10) ;; 10% of total votes needed for quorum

;; =====================
;; DATA VARIABLES
;; =====================

;; Proposal counter for unique IDs
(define-data-var proposal-counter uint u0)

;; Total treasury balance
(define-data-var treasury-balance uint u0)

;; Total registered voters (for quorum calculation)
(define-data-var total-voters uint u0)

;; =====================
;; DATA MAPS
;; =====================

;; Proposal storage
(define-map proposals
    { proposal-id: uint }
    {
        creator: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        requested-amount: uint,
        recipient: principal,
        start-block: uint,
        end-block: uint,
        yes-votes: uint,
        no-votes: uint,
        status: (string-ascii 20), ;; "active", "passed", "rejected", "executed"
        executed: bool
    }
)

;; Track individual votes per proposal
(define-map votes
    { proposal-id: uint, voter: principal }
    {
        amount: uint,
        vote-for: bool,
        claimed: bool
    }
)

;; Voting escrow - locked funds per voter
(define-map escrow-balances
    { voter: principal }
    { balance: uint }
)

;; Registered voters
(define-map registered-voters
    { voter: principal }
    { registered: bool, registration-block: uint }
)

;; =====================
;; PRIVATE FUNCTIONS
;; =====================

;; Check if caller is the contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT-OWNER)
)

;; Calculate if quorum is met
(define-private (quorum-met (total-votes uint))
    (let ((required-votes (/ (* (var-get total-voters) QUORUM-PERCENTAGE) u100)))
        (>= total-votes (if (> required-votes u0) required-votes u1))
    )
)

;; =====================
;; PUBLIC FUNCTIONS
;; =====================

;; Register as a voter
(define-public (register-voter)
    (let ((caller tx-sender))
        (if (is-some (map-get? registered-voters { voter: caller }))
            (ok true)
            (begin
                (map-set registered-voters
                    { voter: caller }
                    { registered: true, registration-block: stacks-block-height }
                )
                (var-set total-voters (+ (var-get total-voters) u1))
                (ok true)
            )
        )
    )
)

;; Deposit STX into voting escrow
(define-public (deposit-escrow (amount uint))
    (let (
        (caller tx-sender)
        (current-balance (default-to { balance: u0 } (map-get? escrow-balances { voter: caller })))
    )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (try! (stx-transfer? amount caller (as-contract tx-sender)))
        (map-set escrow-balances
            { voter: caller }
            { balance: (+ (get balance current-balance) amount) }
        )
        (ok (+ (get balance current-balance) amount))
    )
)

;; Withdraw from escrow (only if not actively voting)
(define-public (withdraw-escrow (amount uint))
    (let (
        (caller tx-sender)
        (current-balance (default-to { balance: u0 } (map-get? escrow-balances { voter: caller })))
    )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= (get balance current-balance) amount) ERR-INSUFFICIENT-FUNDS)
        (try! (as-contract (stx-transfer? amount tx-sender caller)))
        (map-set escrow-balances
            { voter: caller }
            { balance: (- (get balance current-balance) amount) }
        )
        (ok (- (get balance current-balance) amount))
    )
)

;; Contribute to treasury
(define-public (fund-treasury (amount uint))
    (begin
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set treasury-balance (+ (var-get treasury-balance) amount))
        (ok (var-get treasury-balance))
    )
)

;; Submit a new proposal
(define-public (submit-proposal
    (title (string-ascii 100))
    (description (string-ascii 500))
    (requested-amount uint)
    (recipient principal)
    (duration uint)
)
    (let (
        (proposal-id (+ (var-get proposal-counter) u1))
        (caller tx-sender)
        (voter-info (map-get? registered-voters { voter: caller }))
    )
        ;; Must be registered voter
        (asserts! (is-some voter-info) ERR-NOT-AUTHORIZED)
        ;; Validate duration
        (asserts! (and (>= duration MIN-PROPOSAL-DURATION) (<= duration MAX-PROPOSAL-DURATION)) ERR-INVALID-DURATION)
        ;; Validate requested amount
        (asserts! (> requested-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= requested-amount (var-get treasury-balance)) ERR-TREASURY-INSUFFICIENT)

        ;; Create the proposal
        (map-set proposals
            { proposal-id: proposal-id }
            {
                creator: caller,
                title: title,
                description: description,
                requested-amount: requested-amount,
                recipient: recipient,
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height duration),
                yes-votes: u0,
                no-votes: u0,
                status: "active",
                executed: false
            }
        )

        ;; Increment counter
        (var-set proposal-counter proposal-id)
        (ok proposal-id)
    )
)

;; Cast a vote on a proposal
(define-public (cast-vote (proposal-id uint) (vote-for bool) (vote-amount uint))
    (let (
        (caller tx-sender)
        (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
        (escrow (default-to { balance: u0 } (map-get? escrow-balances { voter: caller })))
        (existing-vote (map-get? votes { proposal-id: proposal-id, voter: caller }))
    )
        ;; Check proposal is active
        (asserts! (is-eq (get status proposal) "active") ERR-PROPOSAL-NOT-ACTIVE)
        ;; Check not expired
        (asserts! (<= stacks-block-height (get end-block proposal)) ERR-PROPOSAL-EXPIRED)
        ;; Check not already voted
        (asserts! (is-none existing-vote) ERR-ALREADY-VOTED)
        ;; Check minimum vote amount
        (asserts! (>= vote-amount MIN-VOTE-AMOUNT) ERR-INVALID-AMOUNT)
        ;; Check sufficient escrow balance
        (asserts! (>= (get balance escrow) vote-amount) ERR-INSUFFICIENT-FUNDS)

        ;; Record the vote
        (map-set votes
            { proposal-id: proposal-id, voter: caller }
            { amount: vote-amount, vote-for: vote-for, claimed: false }
        )

        ;; Update proposal vote counts
        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal {
                yes-votes: (if vote-for (+ (get yes-votes proposal) vote-amount) (get yes-votes proposal)),
                no-votes: (if vote-for (get no-votes proposal) (+ (get no-votes proposal) vote-amount))
            })
        )

        ;; Lock the vote amount (reduce available escrow)
        (map-set escrow-balances
            { voter: caller }
            { balance: (- (get balance escrow) vote-amount) }
        )

        (ok true)
    )
)

;; Finalize a proposal after voting period ends
(define-public (finalize-proposal (proposal-id uint))
    (let (
        (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
        (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
    )
        ;; Check proposal is still active
        (asserts! (is-eq (get status proposal) "active") ERR-PROPOSAL-NOT-ACTIVE)
        ;; Check voting period has ended
        (asserts! (> stacks-block-height (get end-block proposal)) ERR-PROPOSAL-STILL-ACTIVE)

        ;; Determine outcome
        (let ((passed (and
                (quorum-met total-votes)
                (> (get yes-votes proposal) (get no-votes proposal))
            )))
            (map-set proposals
                { proposal-id: proposal-id }
                (merge proposal {
                    status: (if passed "passed" "rejected")
                })
            )
            (ok passed)
        )
    )
)

;; Execute a passed proposal (disburse treasury funds)
(define-public (execute-proposal (proposal-id uint))
    (let (
        (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
    )
        ;; Check proposal passed
        (asserts! (is-eq (get status proposal) "passed") ERR-PROPOSAL-NOT-ACTIVE)
        ;; Check not already executed
        (asserts! (not (get executed proposal)) ERR-ALREADY-EXECUTED)
        ;; Check treasury has sufficient funds
        (asserts! (>= (var-get treasury-balance) (get requested-amount proposal)) ERR-TREASURY-INSUFFICIENT)

        ;; Transfer funds from treasury to recipient
        (try! (as-contract (stx-transfer? (get requested-amount proposal) tx-sender (get recipient proposal))))

        ;; Update treasury balance
        (var-set treasury-balance (- (var-get treasury-balance) (get requested-amount proposal)))

        ;; Mark as executed
        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal {
                status: "executed",
                executed: true
            })
        )

        (ok true)
    )
)

;; Claim back escrowed vote amount after proposal is finalized
(define-public (claim-vote-escrow (proposal-id uint))
    (let (
        (caller tx-sender)
        (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
        (vote-record (unwrap! (map-get? votes { proposal-id: proposal-id, voter: caller }) ERR-ESCROW-NOT-FOUND))
        (current-escrow (default-to { balance: u0 } (map-get? escrow-balances { voter: caller })))
    )
        ;; Check proposal is finalized (not active)
        (asserts! (not (is-eq (get status proposal) "active")) ERR-PROPOSAL-STILL-ACTIVE)
        ;; Check not already claimed
        (asserts! (not (get claimed vote-record)) ERR-CANNOT-WITHDRAW)

        ;; Return vote amount to escrow
        (map-set escrow-balances
            { voter: caller }
            { balance: (+ (get balance current-escrow) (get amount vote-record)) }
        )

        ;; Mark as claimed
        (map-set votes
            { proposal-id: proposal-id, voter: caller }
            (merge vote-record { claimed: true })
        )

        (ok (get amount vote-record))
    )
)

;; =====================
;; READ-ONLY FUNCTIONS
;; =====================

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals { proposal-id: proposal-id })
)

;; Get vote details for a specific voter on a proposal
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get escrow balance for a voter
(define-read-only (get-escrow-balance (voter principal))
    (default-to { balance: u0 } (map-get? escrow-balances { voter: voter }))
)

;; Get treasury balance
(define-read-only (get-treasury-balance)
    (var-get treasury-balance)
)

;; Get total proposal count
(define-read-only (get-proposal-count)
    (var-get proposal-counter)
)

;; Get total registered voters
(define-read-only (get-total-voters)
    (var-get total-voters)
)

;; Check if voter is registered
(define-read-only (is-registered-voter (voter principal))
    (is-some (map-get? registered-voters { voter: voter }))
)

;; Check if proposal is still active for voting
(define-read-only (is-proposal-active (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal (and
            (is-eq (get status proposal) "active")
            (<= stacks-block-height (get end-block proposal))
        )
        false
    )
)

;; Get voting statistics for a proposal
(define-read-only (get-proposal-stats (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal (some {
            yes-votes: (get yes-votes proposal),
            no-votes: (get no-votes proposal),
            total-votes: (+ (get yes-votes proposal) (get no-votes proposal)),
            status: (get status proposal),
            blocks-remaining: (if (> (get end-block proposal) stacks-block-height)
                (- (get end-block proposal) stacks-block-height)
                u0
            )
        })
        none
    )
)
