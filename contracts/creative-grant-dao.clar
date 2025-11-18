;; Creative Grant DAO - Fund Emerging Digital Creators
;; A decentralized system for managing grant proposals and community voting

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-member (err u101))
(define-constant err-already-member (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-proposal-not-found (err u105))
(define-constant err-voting-ended (err u106))
(define-constant err-voting-active (err u107))
(define-constant err-already-voted (err u108))
(define-constant err-not-approved (err u109))
(define-constant err-already-executed (err u110))
(define-constant err-invalid-delegate (err u111))
(define-constant err-cannot-delegate-self (err u112))
(define-constant err-quorum-not-met (err u113))
(define-constant err-invalid-proposal-id (err u114))
(define-constant err-description-too-long (err u115))

;; Governance parameters
(define-constant min-proposal-amount u100)
(define-constant max-proposal-amount u10000)
(define-constant voting-period u1440) ;; ~10 days in blocks
(define-constant quorum-percentage u20) ;; 20% of total voting power
(define-constant approval-threshold u60) ;; 60% of votes cast
(define-constant initial-voting-power u100)
(define-constant max-description-length u500)

;; Data Variables
(define-data-var proposal-count uint u0)
(define-data-var total-members uint u0)
(define-data-var total-voting-power uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var total-grants-distributed uint u0)
(define-data-var emergency-mode bool false)

;; Data Maps

;; Member registry
(define-map members
  principal
  {
    voting-power: uint,
    proposals-submitted: uint,
    votes-cast: uint,
    delegated-to: (optional principal),
    reputation-score: uint,
    join-height: uint,
    is-active: bool
  }
)

;; Proposal storage
(define-map proposals
  uint
  {
    proposer: principal,
    recipient: principal,
    amount: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    votes-for: uint,
    votes-against: uint,
    start-height: uint,
    end-height: uint,
    status: (string-ascii 20),
    executed: bool,
    total-voters: uint
  }
)

;; Vote tracking
(define-map votes
  { proposal-id: uint, voter: principal }
  { vote: bool, voting-power: uint, height: uint }
)

;; Delegation tracking
(define-map delegation-received
  principal
  { total-delegated: uint, delegator-count: uint }
)

;; Treasury deposits tracking
(define-map treasury-deposits
  principal
  { total-deposited: uint, deposit-count: uint }
)

;; Private Functions

(define-private (is-member (account principal))
  (is-some (map-get? members account))
)

(define-private (get-member-voting-power (account principal))
  (let (
    (member-data (map-get? members account))
  )
    (match member-data
      member-info (get voting-power member-info)
      u0
    )
  )
)

(define-private (calculate-effective-voting-power (account principal))
  (let (
    (base-power (get-member-voting-power account))
    (delegated-data (default-to { total-delegated: u0, delegator-count: u0 } 
                                 (map-get? delegation-received account)))
  )
    (+ base-power (get total-delegated delegated-data))
  )
)

(define-private (is-voting-active (proposal-id uint))
  (let (
    (proposal-data (map-get? proposals proposal-id))
  )
    (match proposal-data
      proposal
        (and 
          (< stacks-block-height (get end-height proposal))
          (is-eq (get status proposal) "active")
        )
      false
    )
  )
)

(define-private (has-voted (proposal-id uint) (voter principal))
  (is-some (map-get? votes { proposal-id: proposal-id, voter: voter }))
)

(define-private (update-member-reputation (member principal) (points uint))
  (let (
    (member-data (unwrap! (map-get? members member) (err err-not-member)))
    (current-reputation (get reputation-score member-data))
  )
    (map-set members member
      (merge member-data { reputation-score: (+ current-reputation points) })
    )
    (ok true)
  )
)

(define-private (meets-quorum (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal-data
      (let (
        (total-votes (+ (get votes-for proposal-data) (get votes-against proposal-data)))
        (required-votes (/ (* (var-get total-voting-power) quorum-percentage) u100))
      )
        (>= total-votes required-votes)
      )
    false
  )
)

(define-private (is-approved (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal-data
      (let (
        (votes-for (get votes-for proposal-data))
        (votes-against (get votes-against proposal-data))
        (total-votes (+ votes-for votes-against))
      )
        (and
          (> total-votes u0)
          (>= (* votes-for u100) (* total-votes approval-threshold))
        )
      )
    false
  )
)

;; Public Functions

;; Member registration
(define-public (register-member)
  (let (
    (sender tx-sender)
  )
    (asserts! (not (is-member sender)) err-already-member)
    
    (map-set members sender {
      voting-power: initial-voting-power,
      proposals-submitted: u0,
      votes-cast: u0,
      delegated-to: none,
      reputation-score: u0,
      join-height: stacks-block-height,
      is-active: true
    })
    
    (var-set total-members (+ (var-get total-members) u1))
    (var-set total-voting-power (+ (var-get total-voting-power) initial-voting-power))
    
    (ok true)
  )
)

;; Submit grant proposal
(define-public (submit-proposal 
    (recipient principal) 
    (amount uint) 
    (title (string-ascii 100)) 
    (description (string-ascii 500)))
  (let (
    (sender tx-sender)
    (new-id (+ (var-get proposal-count) u1))
    (member-data (unwrap! (map-get? members sender) err-not-member))
  )
    (asserts! (is-member sender) err-not-member)
    (asserts! (>= amount min-proposal-amount) err-invalid-amount)
    (asserts! (<= amount max-proposal-amount) err-invalid-amount)
    (asserts! (<= amount (var-get treasury-balance)) err-insufficient-funds)
    
    (map-set proposals new-id {
      proposer: sender,
      recipient: recipient,
      amount: amount,
      title: title,
      description: description,
      votes-for: u0,
      votes-against: u0,
      start-height: stacks-block-height,
      end-height: (+ stacks-block-height voting-period),
      status: "active",
      executed: false,
      total-voters: u0
    })
    
    (map-set members sender
      (merge member-data 
        { proposals-submitted: (+ (get proposals-submitted member-data) u1) }
      )
    )
    
    (var-set proposal-count new-id)
    (ok new-id)
  )
)

;; Cast vote on proposal
(define-public (cast-vote (proposal-id uint) (vote-for bool))
  (let (
    (sender tx-sender)
    (proposal-data (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
    (member-data (unwrap! (map-get? members sender) err-not-member))
    (effective-power (calculate-effective-voting-power sender))
  )
    (asserts! (is-member sender) err-not-member)
    (asserts! (is-voting-active proposal-id) err-voting-ended)
    (asserts! (not (has-voted proposal-id sender)) err-already-voted)
    
    (map-set votes
      { proposal-id: proposal-id, voter: sender }
      { vote: vote-for, voting-power: effective-power, height: stacks-block-height }
    )
    
    (map-set proposals proposal-id
      (merge proposal-data {
        votes-for: (if vote-for 
                      (+ (get votes-for proposal-data) effective-power)
                      (get votes-for proposal-data)),
        votes-against: (if vote-for
                          (get votes-against proposal-data)
                          (+ (get votes-against proposal-data) effective-power)),
        total-voters: (+ (get total-voters proposal-data) u1)
      })
    )
    
    (map-set members sender
      (merge member-data { votes-cast: (+ (get votes-cast member-data) u1) })
    )
    
    (unwrap! (update-member-reputation sender u10) err-not-member)
    
    (ok true)
  )
)

;; Execute approved proposal
(define-public (execute-proposal (proposal-id uint))
  (let (
    (proposal-data (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
    (amount (get amount proposal-data))
    (recipient (get recipient proposal-data))
    (proposer (get proposer proposal-data))
  )
    (asserts! (not (get executed proposal-data)) err-already-executed)
    (asserts! (>= stacks-block-height (get end-height proposal-data)) err-voting-active)
    (asserts! (meets-quorum proposal-id) err-quorum-not-met)
    (asserts! (is-approved proposal-id) err-not-approved)
    (asserts! (<= amount (var-get treasury-balance)) err-insufficient-funds)
    
    (map-set proposals proposal-id
      (merge proposal-data { 
        executed: true,
        status: "executed"
      })
    )
    
    (var-set treasury-balance (- (var-get treasury-balance) amount))
    (var-set total-grants-distributed (+ (var-get total-grants-distributed) amount))
    
    (unwrap! (update-member-reputation proposer u50) err-not-member)
    
    (ok true)
  )
)

;; Deposit funds to treasury
(define-public (deposit-funds (amount uint))
  (let (
    (sender tx-sender)
    (current-deposits (default-to { total-deposited: u0, deposit-count: u0 }
                                   (map-get? treasury-deposits sender)))
  )
    (asserts! (> amount u0) err-invalid-amount)
    
    (var-set treasury-balance (+ (var-get treasury-balance) amount))
    
    (map-set treasury-deposits sender {
      total-deposited: (+ (get total-deposited current-deposits) amount),
      deposit-count: (+ (get deposit-count current-deposits) u1)
    })
    
    (ok true)
  )
)

;; Delegate voting power
(define-public (delegate-votes (delegate principal))
  (let (
    (sender tx-sender)
    (member-data (unwrap! (map-get? members sender) err-not-member))
    (voting-power (get voting-power member-data))
    (current-delegate (get delegated-to member-data))
    (delegate-received (default-to { total-delegated: u0, delegator-count: u0 }
                                   (map-get? delegation-received delegate)))
  )
    (asserts! (is-member sender) err-not-member)
    (asserts! (is-member delegate) err-invalid-delegate)
    (asserts! (not (is-eq sender delegate)) err-cannot-delegate-self)
    
    ;; Remove previous delegation if exists
    (match current-delegate
      prev-delegate
        (let (
          (prev-received (unwrap! (map-get? delegation-received prev-delegate) err-invalid-delegate))
        )
          (map-set delegation-received prev-delegate {
            total-delegated: (- (get total-delegated prev-received) voting-power),
            delegator-count: (- (get delegator-count prev-received) u1)
          })
        )
      true
    )
    
    ;; Add new delegation
    (map-set delegation-received delegate {
      total-delegated: (+ (get total-delegated delegate-received) voting-power),
      delegator-count: (+ (get delegator-count delegate-received) u1)
    })
    
    (map-set members sender
      (merge member-data { delegated-to: (some delegate) })
    )
    
    (ok true)
  )
)

;; Revoke delegation
(define-public (revoke-delegation)
  (let (
    (sender tx-sender)
    (member-data (unwrap! (map-get? members sender) err-not-member))
    (current-delegate (get delegated-to member-data))
    (voting-power (get voting-power member-data))
  )
    (asserts! (is-member sender) err-not-member)
    (asserts! (is-some current-delegate) err-invalid-delegate)
    
    (match current-delegate
      delegate
        (let (
          (delegate-received (unwrap! (map-get? delegation-received delegate) err-invalid-delegate))
        )
          (map-set delegation-received delegate {
            total-delegated: (- (get total-delegated delegate-received) voting-power),
            delegator-count: (- (get delegator-count delegate-received) u1)
          })
          
          (map-set members sender
            (merge member-data { delegated-to: none })
          )
          
          (ok true)
        )
      err-invalid-delegate
    )
  )
)

;; Reject proposal (voting ended without approval)
(define-public (reject-proposal (proposal-id uint))
  (let (
    (proposal-data (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
  )
    (asserts! (>= stacks-block-height (get end-height proposal-data)) err-voting-active)
    (asserts! (not (get executed proposal-data)) err-already-executed)
    (asserts! (or
                (not (meets-quorum proposal-id))
                (not (is-approved proposal-id))
              ) 
              err-not-approved)
    
    (map-set proposals proposal-id
      (merge proposal-data { status: "rejected" })
    )
    
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-proposal-details (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-member-info (account principal))
  (map-get? members account)
)

(define-read-only (get-vote-info (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-treasury-balance)
  (ok (var-get treasury-balance))
)

(define-read-only (get-total-members)
  (ok (var-get total-members))
)

(define-read-only (get-proposal-count)
  (ok (var-get proposal-count))
)

(define-read-only (get-voting-status (proposal-id uint))
  (let (
    (proposal-data (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
    (votes-for (get votes-for proposal-data))
    (votes-against (get votes-against proposal-data))
    (total-votes (+ votes-for votes-against))
  )
    (ok {
      votes-for: votes-for,
      votes-against: votes-against,
      total-votes: total-votes,
      approval-rate: (if (> total-votes u0) 
                        (/ (* votes-for u100) total-votes)
                        u0),
      quorum-met: (meets-quorum proposal-id),
      is-approved: (is-approved proposal-id),
      voting-active: (is-voting-active proposal-id)
    })
  )
)

(define-read-only (get-effective-voting-power (account principal))
  (ok (calculate-effective-voting-power account))
)

(define-read-only (get-delegation-info (delegate principal))
  (ok (default-to { total-delegated: u0, delegator-count: u0 }
                  (map-get? delegation-received delegate)))
)

(define-read-only (get-treasury-stats)
  (ok {
    current-balance: (var-get treasury-balance),
    total-distributed: (var-get total-grants-distributed),
    total-members: (var-get total-members),
    total-proposals: (var-get proposal-count)
  })
)

(define-read-only (check-can-vote (proposal-id uint) (account principal))
  (ok {
    is-member: (is-member account),
    voting-active: (is-voting-active proposal-id),
    already-voted: (has-voted proposal-id account),
    can-vote: (and 
                (is-member account)
                (is-voting-active proposal-id)
                (not (has-voted proposal-id account))
              )
  })
)

(define-read-only (get-deposit-history (account principal))
  (ok (default-to { total-deposited: u0, deposit-count: u0 }
                  (map-get? treasury-deposits account)))
)

;; title: creative-grant-dao
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

