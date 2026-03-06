;; FarmDAO - On-Chain Cooperative Farming System
;; A decentralized cooperative farming platform enabling farmers to pool resources,
;; share costs, and distribute revenues transparently through blockchain technology.

;; ===========================================
;; CONSTANTS
;; ===========================================

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_AMOUNT (err u103))
(define-constant ERR_INSUFFICIENT_BALANCE (err u104))
(define-constant ERR_INVALID_CYCLE (err u105))
(define-constant ERR_CYCLE_CLOSED (err u106))
(define-constant ERR_ALREADY_CLAIMED (err u107))
(define-constant ERR_VOTING_CLOSED (err u108))
(define-constant ERR_ALREADY_VOTED (err u109))
(define-constant ERR_INVALID_PROPOSAL (err u110))

;; Contract constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant MIN_CONTRIBUTION u100) ;; Minimum contribution in STX
(define-constant VOTING_PERIOD u144) ;; Blocks for voting (approximately 1 day)
(define-constant MIN_FARMERS_FOR_CYCLE u3) ;; Minimum farmers needed to start a cycle

;; ===========================================
;; DATA MAPS AND VARIABLES
;; ===========================================

;; Farmer profiles
(define-map farmers
    principal
    {
        total-contributions: uint,
        join-block: uint,
        is-active: bool,
        cycles-participated: uint
    }
)

;; Farming cycles
(define-map farming-cycles
    uint ;; cycle-id
    {
        start-block: uint,
        end-block: (optional uint),
        total-contributions: uint,
        total-expenses: uint,
        total-revenue: uint,
        participating-farmers: uint,
        is-closed: bool
    }
)

;; Farmer contributions per cycle
(define-map farmer-cycle-contributions
    { farmer: principal, cycle-id: uint }
    {
        contribution-amount: uint,
        expense-contribution: uint,
        revenue-claimed: bool,
        share-percentage: uint
    }
)

;; Governance proposals
(define-map proposals
    uint ;; proposal-id
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        voting-end-block: uint,
        yes-votes: uint,
        no-votes: uint,
        total-voters: uint,
        executed: bool,
        proposal-type: (string-ascii 50)
    }
)

;; Farmer votes on proposals
(define-map farmer-votes
    { farmer: principal, proposal-id: uint }
    { vote: bool, voting-power: uint }
)

;; Contract state variables
(define-data-var next-cycle-id uint u1)
(define-data-var current-active-cycle uint u0)
(define-data-var next-proposal-id uint u1)
(define-data-var total-farmers uint u0)
(define-data-var contract-balance uint u0)

;; ===========================================
;; PRIVATE FUNCTIONS
;; ===========================================

;; Calculate percentage share for a farmer in a cycle
(define-private (calculate-share-percentage (farmer-contribution uint) (total-contributions uint))
    (if (> total-contributions u0)
        (/ (* farmer-contribution u10000) total-contributions) ;; Using basis points (10000 = 100%)
        u0
    )
)

;; Check if farmer is registered and active
(define-private (is-registered-farmer (farmer principal))
    (match (map-get? farmers farmer)
        farmer-data (get is-active farmer-data)
        false
    )
)

;; Get farmer's total contribution power (for voting)
(define-private (get-voting-power (farmer principal))
    (match (map-get? farmers farmer)
        farmer-data (get total-contributions farmer-data)
        u0
    )
)

;; Check if proposal voting period is active
(define-private (is-voting-active (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal (< stacks-block-height (get voting-end-block proposal))
        false
    )
)

;; Calculate revenue share for a farmer in a cycle
(define-private (calculate-revenue-share (farmer principal) (cycle-id uint))
    (let (
        (cycle-data (unwrap! (map-get? farming-cycles cycle-id) u0))
        (farmer-contribution (unwrap! (map-get? farmer-cycle-contributions { farmer: farmer, cycle-id: cycle-id }) u0))
        (total-revenue (get total-revenue cycle-data))
        (share-percentage (get share-percentage farmer-contribution))
    )
        (/ (* total-revenue share-percentage) u10000)
    )
)

;; ===========================================
;; PUBLIC FUNCTIONS
;; ===========================================

;; Register as a farmer with initial contribution
(define-public (register-farmer (initial-contribution uint))
    (let (
        (farmer tx-sender)
        (existing-farmer (map-get? farmers farmer))
    )
        ;; Check if farmer already exists
        (asserts! (is-none existing-farmer) ERR_ALREADY_EXISTS)
        ;; Check minimum contribution
        (asserts! (>= initial-contribution MIN_CONTRIBUTION) ERR_INVALID_AMOUNT)
        
        ;; Transfer STX to contract
        (try! (stx-transfer? initial-contribution farmer (as-contract tx-sender)))
        
        ;; Register farmer
        (map-set farmers farmer {
            total-contributions: initial-contribution,
            join-block: stacks-block-height,
            is-active: true,
            cycles-participated: u0
        })
        
        ;; Update contract state
        (var-set total-farmers (+ (var-get total-farmers) u1))
        (var-set contract-balance (+ (var-get contract-balance) initial-contribution))
        
        (ok true)
    )
)

;; Start a new farming cycle
(define-public (start-farming-cycle)
    (let (
        (cycle-id (var-get next-cycle-id))
        (current-active (var-get current-active-cycle))
    )
        ;; Only contract owner can start cycles initially
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        ;; Check if there are enough farmers
        (asserts! (>= (var-get total-farmers) MIN_FARMERS_FOR_CYCLE) ERR_INVALID_CYCLE)
        ;; Check if no active cycle
        (asserts! (is-eq current-active u0) ERR_INVALID_CYCLE)
        
        ;; Create new farming cycle
        (map-set farming-cycles cycle-id {
            start-block: stacks-block-height,
            end-block: none,
            total-contributions: u0,
            total-expenses: u0,
            total-revenue: u0,
            participating-farmers: u0,
            is-closed: false
        })
        
        ;; Update state
        (var-set current-active-cycle cycle-id)
        (var-set next-cycle-id (+ cycle-id u1))
        
        (ok cycle-id)
    )
)

;; Contribute to the current farming cycle
(define-public (contribute-to-cycle (contribution-amount uint))
    (let (
        (farmer tx-sender)
        (cycle-id (var-get current-active-cycle))
        (cycle-data (unwrap! (map-get? farming-cycles cycle-id) ERR_INVALID_CYCLE))
        (existing-contribution (map-get? farmer-cycle-contributions { farmer: farmer, cycle-id: cycle-id }))
    )
        ;; Check if farmer is registered
        (asserts! (is-registered-farmer farmer) ERR_UNAUTHORIZED)
        ;; Check valid cycle
        (asserts! (> cycle-id u0) ERR_INVALID_CYCLE)
        (asserts! (not (get is-closed cycle-data)) ERR_CYCLE_CLOSED)
        ;; Check minimum contribution
        (asserts! (>= contribution-amount MIN_CONTRIBUTION) ERR_INVALID_AMOUNT)
        
        ;; Transfer STX to contract
        (try! (stx-transfer? contribution-amount farmer (as-contract tx-sender)))
        
        ;; Update or create farmer cycle contribution
        (match existing-contribution
            existing-data
            ;; Update existing contribution
            (map-set farmer-cycle-contributions
                { farmer: farmer, cycle-id: cycle-id }
                {
                    contribution-amount: (+ (get contribution-amount existing-data) contribution-amount),
                    expense-contribution: (get expense-contribution existing-data),
                    revenue-claimed: (get revenue-claimed existing-data),
                    share-percentage: u0 ;; Will be calculated when cycle closes
                }
            )
            ;; Create new contribution
            (begin
                (map-set farmer-cycle-contributions
                    { farmer: farmer, cycle-id: cycle-id }
                    {
                        contribution-amount: contribution-amount,
                        expense-contribution: u0,
                        revenue-claimed: false,
                        share-percentage: u0
                    }
                )
                ;; Increment participating farmers count
                (map-set farming-cycles cycle-id
                    (merge cycle-data { participating-farmers: (+ (get participating-farmers cycle-data) u1) })
                )
            )
        )
        
        ;; Update cycle total contributions
        (map-set farming-cycles cycle-id
            (merge cycle-data { total-contributions: (+ (get total-contributions cycle-data) contribution-amount) })
        )
        
        ;; Update farmer's total contributions
        (match (map-get? farmers farmer)
            farmer-data
            (map-set farmers farmer
                (merge farmer-data { total-contributions: (+ (get total-contributions farmer-data) contribution-amount) })
            )
            true ;; If farmer not found, we already validated they exist above
        )
        
        ;; Update contract balance
        (var-set contract-balance (+ (var-get contract-balance) contribution-amount))
        
        (ok true)
    )
)

;; Contribute to farming expenses
(define-public (contribute-expense (expense-amount uint))
    (let (
        (farmer tx-sender)
        (cycle-id (var-get current-active-cycle))
        (cycle-data (unwrap! (map-get? farming-cycles cycle-id) ERR_INVALID_CYCLE))
        (farmer-contribution (unwrap! (map-get? farmer-cycle-contributions { farmer: farmer, cycle-id: cycle-id }) ERR_NOT_FOUND))
    )
        ;; Check if farmer is participating in current cycle
        (asserts! (is-registered-farmer farmer) ERR_UNAUTHORIZED)
        (asserts! (> cycle-id u0) ERR_INVALID_CYCLE)
        (asserts! (not (get is-closed cycle-data)) ERR_CYCLE_CLOSED)
        (asserts! (> expense-amount u0) ERR_INVALID_AMOUNT)
        
        ;; Transfer STX to contract
        (try! (stx-transfer? expense-amount farmer (as-contract tx-sender)))
        
        ;; Update farmer's expense contribution
        (map-set farmer-cycle-contributions
            { farmer: farmer, cycle-id: cycle-id }
            (merge farmer-contribution { expense-contribution: (+ (get expense-contribution farmer-contribution) expense-amount) })
        )
        
        ;; Update cycle total expenses
        (map-set farming-cycles cycle-id
            (merge cycle-data { total-expenses: (+ (get total-expenses cycle-data) expense-amount) })
        )
        
        ;; Update contract balance
        (var-set contract-balance (+ (var-get contract-balance) expense-amount))
        
        (ok true)
    )
)

;; Record revenue for a farming cycle (only contract owner)
(define-public (record-revenue (cycle-id uint) (revenue-amount uint))
    (let (
        (cycle-data (unwrap! (map-get? farming-cycles cycle-id) ERR_INVALID_CYCLE))
    )
        ;; Only contract owner can record revenue
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (not (get is-closed cycle-data)) ERR_CYCLE_CLOSED)
        (asserts! (> revenue-amount u0) ERR_INVALID_AMOUNT)
        
        ;; Update cycle revenue
        (map-set farming-cycles cycle-id
            (merge cycle-data { total-revenue: revenue-amount })
        )
        
        (ok true)
    )
)

;; Close a farming cycle and calculate shares
(define-public (close-farming-cycle (cycle-id uint))
    (let (
        (cycle-data (unwrap! (map-get? farming-cycles cycle-id) ERR_INVALID_CYCLE))
        (total-contributions (get total-contributions cycle-data))
    )
        ;; Only contract owner can close cycles
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (not (get is-closed cycle-data)) ERR_CYCLE_CLOSED)
        (asserts! (> total-contributions u0) ERR_INVALID_CYCLE)
        
        ;; Close the cycle
        (map-set farming-cycles cycle-id
            (merge cycle-data {
                end-block: (some stacks-block-height),
                is-closed: true
            })
        )
        
        ;; Reset active cycle if this was the active one
        (if (is-eq cycle-id (var-get current-active-cycle))
            (var-set current-active-cycle u0)
            true
        )
        
        (ok true)
    )
)

;; Claim revenue share from a completed cycle
(define-public (claim-revenue-share (cycle-id uint))
    (let (
        (farmer tx-sender)
        (cycle-data (unwrap! (map-get? farming-cycles cycle-id) ERR_INVALID_CYCLE))
        (farmer-contribution (unwrap! (map-get? farmer-cycle-contributions { farmer: farmer, cycle-id: cycle-id }) ERR_NOT_FOUND))
        (total-contributions (get total-contributions cycle-data))
        (total-revenue (get total-revenue cycle-data))
        (farmer-contrib-amount (get contribution-amount farmer-contribution))
        (share-percentage (calculate-share-percentage farmer-contrib-amount total-contributions))
        (revenue-share (/ (* total-revenue share-percentage) u10000))
    )
        ;; Check if cycle is closed and revenue is available
        (asserts! (get is-closed cycle-data) ERR_INVALID_CYCLE)
        (asserts! (> total-revenue u0) ERR_INVALID_AMOUNT)
        (asserts! (not (get revenue-claimed farmer-contribution)) ERR_ALREADY_CLAIMED)
        (asserts! (> revenue-share u0) ERR_INVALID_AMOUNT)
        
        ;; Update farmer's share percentage if not set
        (if (is-eq (get share-percentage farmer-contribution) u0)
            (map-set farmer-cycle-contributions
                { farmer: farmer, cycle-id: cycle-id }
                (merge farmer-contribution { share-percentage: share-percentage })
            )
            true
        )
        
        ;; Transfer revenue share to farmer
        (try! (as-contract (stx-transfer? revenue-share tx-sender farmer)))
        
        ;; Mark as claimed
        (map-set farmer-cycle-contributions
            { farmer: farmer, cycle-id: cycle-id }
            (merge farmer-contribution { revenue-claimed: true })
        )
        
        ;; Update contract balance
        (var-set contract-balance (- (var-get contract-balance) revenue-share))
        
        (ok revenue-share)
    )
)

;; Create a governance proposal
(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (proposal-type (string-ascii 50)))
    (let (
        (proposal-id (var-get next-proposal-id))
        (proposer tx-sender)
        (voting-end (+ stacks-block-height VOTING_PERIOD))
    )
        ;; Check if proposer is a registered farmer
        (asserts! (is-registered-farmer proposer) ERR_UNAUTHORIZED)
        
        ;; Create proposal
        (map-set proposals proposal-id {
            proposer: proposer,
            title: title,
            description: description,
            voting-end-block: voting-end,
            yes-votes: u0,
            no-votes: u0,
            total-voters: u0,
            executed: false,
            proposal-type: proposal-type
        })
        
        ;; Update next proposal ID
        (var-set next-proposal-id (+ proposal-id u1))
        
        (ok proposal-id)
    )
)

;; Vote on a governance proposal
(define-public (vote-on-proposal (proposal-id uint) (vote bool))
    (let (
        (farmer tx-sender)
        (proposal-data (unwrap! (map-get? proposals proposal-id) ERR_INVALID_PROPOSAL))
        (existing-vote (map-get? farmer-votes { farmer: farmer, proposal-id: proposal-id }))
        (voting-power (get-voting-power farmer))
    )
        ;; Check if farmer is registered and has voting power
        (asserts! (is-registered-farmer farmer) ERR_UNAUTHORIZED)
        (asserts! (> voting-power u0) ERR_UNAUTHORIZED)
        ;; Check if voting is still active
        (asserts! (is-voting-active proposal-id) ERR_VOTING_CLOSED)
        ;; Check if farmer hasn't voted yet
        (asserts! (is-none existing-vote) ERR_ALREADY_VOTED)
        
        ;; Record vote
        (map-set farmer-votes
            { farmer: farmer, proposal-id: proposal-id }
            { vote: vote, voting-power: voting-power }
        )
        
        ;; Update proposal vote counts
        (if vote
            ;; Yes vote
            (map-set proposals proposal-id
                (merge proposal-data {
                    yes-votes: (+ (get yes-votes proposal-data) voting-power),
                    total-voters: (+ (get total-voters proposal-data) u1)
                })
            )
            ;; No vote
            (map-set proposals proposal-id
                (merge proposal-data {
                    no-votes: (+ (get no-votes proposal-data) voting-power),
                    total-voters: (+ (get total-voters proposal-data) u1)
                })
            )
        )
        
        (ok true)
    )
)

;; ===========================================
;; READ-ONLY FUNCTIONS
;; ===========================================

;; Get farmer information
(define-read-only (get-farmer-info (farmer principal))
    (map-get? farmers farmer)
)

;; Get farming cycle information
(define-read-only (get-cycle-info (cycle-id uint))
    (map-get? farming-cycles cycle-id)
)

;; Get farmer's contribution in a specific cycle
(define-read-only (get-farmer-cycle-contribution (farmer principal) (cycle-id uint))
    (map-get? farmer-cycle-contributions { farmer: farmer, cycle-id: cycle-id })
)

;; Get proposal information
(define-read-only (get-proposal-info (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Get farmer's vote on a proposal
(define-read-only (get-farmer-vote (farmer principal) (proposal-id uint))
    (map-get? farmer-votes { farmer: farmer, proposal-id: proposal-id })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
    {
        total-farmers: (var-get total-farmers),
        current-active-cycle: (var-get current-active-cycle),
        next-cycle-id: (var-get next-cycle-id),
        next-proposal-id: (var-get next-proposal-id),
        contract-balance: (var-get contract-balance)
    }
)
