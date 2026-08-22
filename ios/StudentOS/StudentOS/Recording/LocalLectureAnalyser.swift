import Foundation
import NaturalLanguage

/// Extractive, on-device lecture analysis.
///
/// Not as good as a large model — but it never leaves the phone, it always
/// works, and it produces genuinely useful structure rather than a wall of text.
struct LocalLectureAnalyser {
    /// Phrases that reliably mark a professor telling you what matters.
    static let emphasisMarkers: [(String, String)] = [
        ("will be on the exam", "flagged as examinable"),
        ("on the exam", "flagged as examinable"),
        ("in the exam", "flagged as examinable"),
        ("you should definitely", "explicitly told you to know this"),
        ("make sure you", "explicitly told you to know this"),
        ("this is important", "called it important"),
        ("the key idea", "called it a key idea"),
        ("the most important", "called it the most important part"),
        ("remember that", "asked you to remember it"),
        ("don't forget", "asked you to remember it"),
        ("common mistake", "warned about a common mistake"),
        ("students often get", "warned about a common mistake"),
        ("come up again", "said it recurs later in the course")
    ]

    static let actionMarkers = [
        "read chapter", "read section", "have a look at", "try question", "problem set",
        "due next", "hand in", "submit by", "before next week", "for next lecture", "homework"
    ]

    func analyse(transcript: Transcript, courseTitle: String?, attachments: [LectureAttachment]) -> LectureNotes {
        var notes = LectureNotes()
        notes.generatedBy = "on-device"
        notes.generatedAt = Date()

        let sentences = self.sentences(in: transcript)
        guard !sentences.isEmpty else { return notes }

        // --- Key terms via linguistic tagging + frequency ---
        let terms = keyTerms(in: transcript.fullText, limit: 14)
        notes.conceptNames = terms

        // --- Summary: highest-scoring sentences, in original order ---
        let ranked = rank(sentences: sentences, terms: terms)
        let summarySentences = ranked.prefix(4).sorted { $0.index < $1.index }.map(\.text)
        notes.summary = summarySentences.joined(separator: " ")

        // --- Outline: one line per fifth of the lecture ---
        notes.outline = outline(sentences: sentences, ranked: ranked)

        // --- Key points ---
        notes.keyPoints = ranked.prefix(10).sorted { $0.index < $1.index }.map { item in
            LectureNotes.KeyPoint(
                text: item.text,
                timestamp: item.start,
                conceptName: terms.first { item.text.lowercased().contains($0.lowercased()) }
            )
        }

        // --- Definitions: "X is a ...", "we call this X" ---
        notes.definitions = definitions(in: sentences, terms: terms)

        // --- Professor emphasis ---
        notes.professorEmphasis = sentences.compactMap { sentence in
            let lower = sentence.text.lowercased()
            guard let marker = Self.emphasisMarkers.first(where: { lower.contains($0.0) }) else { return nil }
            return LectureNotes.Emphasis(quote: sentence.text.trimmingCharacters(in: .whitespaces), timestamp: sentence.start, reason: marker.1)
        }

        // --- Action items ---
        notes.actionItems = sentences
            .filter { sentence in Self.actionMarkers.contains { sentence.text.lowercased().contains($0) } }
            .map { $0.text.trimmingCharacters(in: .whitespaces) }
            .uniqued()

        // --- Questions raised in the room ---
        notes.openQuestions = sentences
            .filter { $0.text.trimmingCharacters(in: .whitespaces).hasSuffix("?") }
            .map { LectureNotes.OpenQuestion(question: $0.text.trimmingCharacters(in: .whitespaces)) }
            .prefix(8)
            .map { $0 }

        // --- Slides text folds into the concept list ---
        let slideText = attachments.map(\.extractedText).joined(separator: " ")
        if !slideText.isEmpty {
            notes.conceptNames = (notes.conceptNames + keyTerms(in: slideText, limit: 6)).uniqued()
        }

        notes.suggestedRevisionMinutes = suggestedRevisionMinutes(
            durationSeconds: transcript.segments.last?.end ?? 0,
            conceptCount: notes.conceptNames.count
        )

        if let courseTitle, notes.summary.isEmpty {
            notes.summary = "Notes from \(courseTitle)."
        }
        return notes
    }

    // MARK: - Internals

    struct Sentence {
        var index: Int
        var text: String
        var start: Double
        var score: Double = 0
    }

    func sentences(in transcript: Transcript) -> [Sentence] {
        var out: [Sentence] = []
        var index = 0
        for segment in transcript.segments {
            let tokenizer = NLTokenizer(unit: .sentence)
            tokenizer.string = segment.text
            tokenizer.enumerateTokens(in: segment.text.startIndex..<segment.text.endIndex) { range, _ in
                let text = String(segment.text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
                if text.count > 12 {
                    out.append(Sentence(index: index, text: text, start: segment.start))
                    index += 1
                }
                return true
            }
        }
        return out
    }

    /// Noun phrases and technical terms, ranked by frequency with stop-word and
    /// filler removal.
    func keyTerms(in text: String, limit: Int) -> [String] {
        guard !text.isEmpty else { return [] }
        let tagger = NLTagger(tagSchemes: [.lexicalClass, .lemma])
        tagger.string = text
        var counts: [String: Int] = [:]
        var display: [String: String] = [:]

        var currentPhrase: [String] = []
        let options: NLTagger.Options = [.omitPunctuation, .omitWhitespace, .omitOther]
        tagger.enumerateTags(in: text.startIndex..<text.endIndex, unit: .word, scheme: .lexicalClass, options: options) { tag, range in
            let word = String(text[range])
            let lower = word.lowercased()
            if tag == .noun || tag == .adjective, !Self.stopWords.contains(lower), lower.count > 2 {
                currentPhrase.append(word)
                if currentPhrase.count > 3 { currentPhrase.removeFirst() }
            } else {
                if currentPhrase.count >= 1 {
                    let phrase = currentPhrase.joined(separator: " ")
                    let key = phrase.lowercased()
                    counts[key, default: 0] += currentPhrase.count
                    display[key] = phrase
                }
                currentPhrase = []
            }
            return true
        }
        if !currentPhrase.isEmpty {
            let phrase = currentPhrase.joined(separator: " ")
            counts[phrase.lowercased(), default: 0] += currentPhrase.count
            display[phrase.lowercased()] = phrase
        }

        return counts
            .filter { $0.value >= 2 }
            .sorted { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value > rhs.value }
                return lhs.key.count > rhs.key.count
            }
            .prefix(limit)
            .compactMap { display[$0.key] }
    }

    private func rank(sentences: [Sentence], terms: [String]) -> [Sentence] {
        let lowerTerms = terms.map { $0.lowercased() }
        return sentences.map { sentence -> Sentence in
            var scored = sentence
            let lower = sentence.text.lowercased()
            var score = 0.0
            for term in lowerTerms where lower.contains(term) { score += 1.5 }
            for (marker, _) in Self.emphasisMarkers where lower.contains(marker) { score += 3 }
            if lower.contains(" is defined as ") || lower.contains(" means that ") || lower.contains(" is a ") { score += 1.2 }
            // Mild preference for mid-length sentences: very short ones are
            // fragments, very long ones are transcription run-ons.
            let words = lower.split(separator: " ").count
            score += words >= 8 && words <= 32 ? 0.8 : 0
            scored.score = score
            return scored
        }
        .sorted { $0.score > $1.score }
    }

    private func outline(sentences: [Sentence], ranked: [Sentence]) -> [String] {
        guard sentences.count > 5 else { return sentences.map(\.text) }
        let buckets = 5
        let perBucket = max(1, sentences.count / buckets)
        var out: [String] = []
        for bucket in 0..<buckets {
            let range = (bucket * perBucket)..<min(sentences.count, (bucket + 1) * perBucket)
            guard !range.isEmpty else { continue }
            let slice = sentences[range]
            let best = ranked.first { candidate in slice.contains { $0.index == candidate.index } }
            if let best { out.append(best.text) }
        }
        return out
    }

    private func definitions(in sentences: [Sentence], terms: [String]) -> [String: String] {
        var out: [String: String] = [:]
        let connectors = [" is defined as ", " is called ", " refers to ", " means ", " is a ", " is the "]
        for sentence in sentences {
            let lower = sentence.text.lowercased()
            guard let connector = connectors.first(where: { lower.contains($0) }) else { continue }
            guard let range = lower.range(of: connector) else { continue }
            let subject = String(lower[lower.startIndex..<range.lowerBound])
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let term = terms.first(where: { subject.hasSuffix($0.lowercased()) || subject == $0.lowercased() }) else { continue }
            if out[term] == nil { out[term] = sentence.text.trimmingCharacters(in: .whitespaces) }
        }
        return out
    }

    private func suggestedRevisionMinutes(durationSeconds: Double, conceptCount: Int) -> Int {
        let base = Int((durationSeconds / 60) * 0.22)
        return min(45, max(10, base + conceptCount))
    }

    static let stopWords: Set<String> = [
        "thing", "things", "stuff", "way", "ways", "lot", "bit", "kind", "sort", "example", "examples",
        "time", "times", "today", "week", "lecture", "class", "course", "slide", "slides", "question",
        "questions", "answer", "people", "person", "one", "two", "three", "okay", "right", "yeah",
        "sure", "point", "points", "part", "parts", "case", "cases", "number", "numbers", "problem",
        "problems", "idea", "ideas", "everyone", "everybody", "something", "anything", "nothing"
    ]
}
