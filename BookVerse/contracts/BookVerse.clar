;; BookVerse
;; A decentralized publishing platform with chapter-based releases and reader community approval

;; Constants (publishing industry themed)
(define-constant PUBLISHER_CHIEF tx-sender)
(define-constant MIN_READER_PLEDGE u400)
(define-constant REVIEW_PERIOD u1200) ;; ~12.5 days in blocks
(define-constant READER_APPROVAL u680) ;; 68.0% represented as 680/1000
(define-constant MAX_BOOK_ADVANCE u900000000)
(define-constant MIN_TITLE_LENGTH u8)
(define-constant MIN_SYNOPSIS_LENGTH u20)

;; Error codes (publishing industry semantics)
(define-constant ERR_AUTHOR_ONLY (err u800))
(define-constant ERR_INVALID_MANUSCRIPT (err u801))
(define-constant ERR_DUPLICATE_PLEDGE (err u802))
(define-constant ERR_INSUFFICIENT_PLEDGE (err u803))
(define-constant ERR_REVIEW_CLOSED (err u804))
(define-constant ERR_CHAPTER_INVALID (err u805))
(define-constant ERR_MANUSCRIPT_NOT_APPROVED (err u806))
(define-constant ERR_INVALID_ADVANCE (err u807))
(define-constant ERR_INVALID_CHAPTER_COUNT (err u808))
(define-constant ERR_INVALID_TITLE (err u809))
(define-constant ERR_INVALID_SYNOPSIS (err u810))

;; Data Maps and Variables
(define-map BookContracts
    { book-id: uint }
    {
        author: principal,
        book-title: (string-ascii 100),
        genre-synopsis: (string-ascii 500),
        total-advance: uint,
        chapter-count: uint,
        current-chapter: uint,
        review-burn-block: uint,
        review-deadline: uint,
        status: (string-ascii 20),
        total-endorsed: uint,
        total-rejected: uint,
        total-reader-weight: uint
    }
)

(define-map ChapterDrafts
    { book-id: uint, chapter-id: uint }
    {
        chapter-budget: uint,
        chapter-outline: (string-ascii 200),
        status: (string-ascii 20),
        manuscript-link: (optional (string-ascii 200))
    }
)

(define-map ReaderPledges
    { book-id: uint, reader: principal }
    {
        pledge-amount: uint,
        endorses-book: bool,
        committed-amount: uint
    }
)

(define-map ReaderProfiles
    { reader: principal }
    { total-committed: uint }
)

(define-data-var book-counter uint u0)

;; Helper function to get current burn block height
(define-private (current-height)
    burn-block-height
)

;; Private functions
(define-private (is-publisher-chief)
    (is-eq tx-sender PUBLISHER_CHIEF)
)

(define-private (influence-weight-from-pledge (pledge-amount uint))
    ;; Direct-proportional voting weight (can evolve later)
    pledge-amount
)

(define-private (is-valid-book-id (book-id uint))
    (and (> book-id u0) (<= book-id (var-get book-counter)))
)

(define-private (is-valid-chapter-id (chapter-id uint) (chapter-count uint))
    (< chapter-id chapter-count)
)

(define-private (is-valid-advance (amount uint))
    (and (> amount u0) (<= amount MAX_BOOK_ADVANCE))
)

(define-private (valid-title (title (string-ascii 100)))
    (>= (len title) MIN_TITLE_LENGTH)
)

(define-private (valid-synopsis (synopsis (string-ascii 500)))
    (>= (len synopsis) MIN_SYNOPSIS_LENGTH)
)

(define-private (validate-endorsement (endorses bool))
    (if endorses true false)
)

(define-private (accumulate-readers (endorses bool) (weight uint) (book-snapshot (tuple (total-endorsed uint) (total-rejected uint) (total-reader-weight uint))))
    (let (
        (safe-endorsement (validate-endorsement endorses))
        (endorsed (get total-endorsed book-snapshot))
        (rejected (get total-rejected book-snapshot))
        (total-weight (get total-reader-weight book-snapshot))
    )
        {
            total-endorsed: (if safe-endorsement (+ endorsed weight) endorsed),
            total-rejected: (if safe-endorsement rejected (+ rejected weight)),
            total-reader-weight: (+ total-weight weight)
        }
    )
)

(define-private (merge-book-tallies (book {
        author: principal,
        book-title: (string-ascii 100),
        genre-synopsis: (string-ascii 500),
        total-advance: uint,
        chapter-count: uint,
        current-chapter: uint,
        review-burn-block: uint,
        review-deadline: uint,
        status: (string-ascii 20),
        total-endorsed: uint,
        total-rejected: uint,
        total-reader-weight: uint
    })
    (updates {
        total-endorsed: uint,
        total-rejected: uint,
        total-reader-weight: uint
    }))
    (merge book
        {
            total-endorsed: (get total-endorsed updates),
            total-rejected: (get total-rejected updates),
            total-reader-weight: (get total-reader-weight updates)
        }
    )
)

;; Public entrypoints

(define-public (submit-book-proposal (book-title (string-ascii 100))
                                     (genre-synopsis (string-ascii 500))
                                     (total-advance uint)
                                     (chapter-count uint))
    (begin
        (asserts! (valid-title book-title) ERR_INVALID_TITLE)
        (asserts! (valid-synopsis genre-synopsis) ERR_INVALID_SYNOPSIS)
        (asserts! (is-valid-advance total-advance) ERR_INVALID_ADVANCE)
        (asserts! (and (> chapter-count u0) (<= chapter-count u12)) ERR_INVALID_CHAPTER_COUNT)

        (let (
              (new-id (+ (var-get book-counter) u1))
              (height (current-height))
        )
            (map-set BookContracts
                { book-id: new-id }
                {
                    author: tx-sender,
                    book-title: book-title,
                    genre-synopsis: genre-synopsis,
                    total-advance: total-advance,
                    chapter-count: chapter-count,
                    current-chapter: u0,
                    review-burn-block: height,
                    review-deadline: (+ height REVIEW_PERIOD),
                    status: "REVIEWING",
                    total-endorsed: u0,
                    total-rejected: u0,
                    total-reader-weight: u0
                }
            )
            (var-set book-counter new-id)
            (ok new-id)
        )
    )
)

(define-public (draft-chapter (book-id uint)
                              (chapter-id uint)
                              (chapter-budget uint)
                              (chapter-outline (string-ascii 200)))
    (begin
        (asserts! (>= (len chapter-outline) MIN_SYNOPSIS_LENGTH) ERR_INVALID_SYNOPSIS)
        (let ((book (unwrap! (map-get? BookContracts {book-id: book-id}) ERR_INVALID_MANUSCRIPT)))
            (asserts! (is-valid-book-id book-id) ERR_INVALID_MANUSCRIPT)
            (asserts! (is-valid-advance chapter-budget) ERR_INVALID_ADVANCE)
            (asserts! (is-valid-chapter-id chapter-id (get chapter-count book)) ERR_CHAPTER_INVALID)
            (asserts! (is-eq (get author book) tx-sender) ERR_AUTHOR_ONLY)

            (map-set ChapterDrafts
                { book-id: book-id, chapter-id: chapter-id }
                {
                    chapter-budget: chapter-budget,
                    chapter-outline: chapter-outline,
                    status: "DRAFTING",
                    manuscript-link: none
                }
            )
            (ok true)
        )
    )
)

(define-public (cast-reader-review (book-id uint) (endorse bool) (pledge-amount uint))
    (let (
        (book (unwrap! (map-get? BookContracts {book-id: book-id}) ERR_INVALID_MANUSCRIPT))
        (height (current-height))
        (weight (influence-weight-from-pledge pledge-amount))
        (endorsement (validate-endorsement endorse))
    )
        (asserts! (is-valid-book-id book-id) ERR_INVALID_MANUSCRIPT)
        (asserts! (>= pledge-amount MIN_READER_PLEDGE) ERR_INSUFFICIENT_PLEDGE)
        (asserts! (<= height (get review-deadline book)) ERR_REVIEW_CLOSED)
        (asserts! (is-none (map-get? ReaderPledges {book-id: book-id, reader: tx-sender})) ERR_DUPLICATE_PLEDGE)

        (try! (stx-transfer? pledge-amount tx-sender (as-contract tx-sender)))

        (map-set ReaderPledges
            {book-id: book-id, reader: tx-sender}
            {
                pledge-amount: pledge-amount,
                endorses-book: endorsement,
                committed-amount: pledge-amount
            }
        )

        (let (
            (tallies (accumulate-readers
                endorsement
                weight
                {
                    total-endorsed: (get total-endorsed book),
                    total-rejected: (get total-rejected book),
                    total-reader-weight: (get total-reader-weight book)
                }
            ))
        )
            (map-set BookContracts
                {book-id: book-id}
                (merge-book-tallies book tallies)
            )
            (ok true)
        )
    )
)

(define-public (upload-chapter-manuscript (book-id uint) (chapter-id uint) (manuscript (string-ascii 200)))
    (let (
        (book (unwrap! (map-get? BookContracts {book-id: book-id}) ERR_INVALID_MANUSCRIPT))
        (chapter (unwrap! (map-get? ChapterDrafts {book-id: book-id, chapter-id: chapter-id}) ERR_CHAPTER_INVALID))
    )
        (asserts! (is-valid-book-id book-id) ERR_INVALID_MANUSCRIPT)
        (asserts! (is-valid-chapter-id chapter-id (get chapter-count book)) ERR_CHAPTER_INVALID)
        (asserts! (is-eq (get author book) tx-sender) ERR_AUTHOR_ONLY)
        (asserts! (is-eq chapter-id (get current-chapter book)) ERR_CHAPTER_INVALID)

        (map-set ChapterDrafts
            {book-id: book-id, chapter-id: chapter-id}
            (merge chapter
                {
                    status: "EDITING",
                    manuscript-link: (some manuscript)
                }
            )
        )
        (ok true)
    )
)

(define-public (release-chapter-payment (book-id uint) (chapter-id uint))
    (let (
        (book (unwrap! (map-get? BookContracts {book-id: book-id}) ERR_INVALID_MANUSCRIPT))
        (chapter (unwrap! (map-get? ChapterDrafts {book-id: book-id, chapter-id: chapter-id}) ERR_CHAPTER_INVALID))
    )
        (asserts! (is-valid-book-id book-id) ERR_INVALID_MANUSCRIPT)
        (asserts! (is-valid-chapter-id chapter-id (get chapter-count book)) ERR_CHAPTER_INVALID)
        (asserts! (is-publisher-chief) ERR_AUTHOR_ONLY)

        (try! (as-contract (stx-transfer? (get chapter-budget chapter) tx-sender (get author book))))

        (map-set ChapterDrafts
            {book-id: book-id, chapter-id: chapter-id}
            (merge chapter {status: "PUBLISHED"})
        )

        (map-set BookContracts
            {book-id: book-id}
            (merge book
                {
                    current-chapter: (+ chapter-id u1),
                    status: (if (>= (+ chapter-id u1) (get chapter-count book))
                        "BESTSELLER"
                        "WRITING"
                    )
                }
            )
        )
        (ok true)
    )
)

;; Read-only view functions
(define-read-only (get-book (book-id uint))
    (map-get? BookContracts {book-id: book-id})
)

(define-read-only (get-chapter (book-id uint) (chapter-id uint))
    (map-get? ChapterDrafts {book-id: book-id, chapter-id: chapter-id})
)

(define-read-only (get-reader-pledge (book-id uint) (reader principal))
    (map-get? ReaderPledges {book-id: book-id, reader: reader})
)

(define-read-only (get-publishing-decision (book-id uint))
    (let ((book (unwrap! (map-get? BookContracts {book-id: book-id}) ERR_INVALID_MANUSCRIPT))
          (height (current-height)))
        (asserts! (is-valid-book-id book-id) ERR_INVALID_MANUSCRIPT)
        (if (>= height (get review-deadline book))
            (let (
                (total-weight (get total-reader-weight book))
                (endorsed (get total-endorsed book))
            )
                (if (and
                    (> total-weight u0)
                    (>= (* endorsed u1000) (* total-weight READER_APPROVAL))
                )
                    (ok "APPROVED")
                    (ok "REJECTED")
                )
            )
            (ok "REVIEW_ACTIVE")
        )
    )
)

(define-read-only (get-book-counter)
    (var-get book-counter)
)

(define-read-only (get-reader-profile (reader principal))
    (default-to { total-committed: u0 } (map-get? ReaderProfiles { reader: reader }))
)