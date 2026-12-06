' Offline Mandarin Pinyin IME Engine for HCT TV Roku (Pure BrightScript)
' Lazy-loads pkg:/source/pinyin_dict.json on first use and builds prefix buckets for fast lookup.
' All characters are Simplified Chinese verified against pkg:/fonts/cjk.ttf.

sub PinyinEnsureInit()
    if m._pinyinReady = true then return

    syll = {}
    phrases = {}
    raw = ReadAsciiFile("pkg:/source/pinyin_dict.json")
    if raw <> invalid and raw <> "" then
        dict = ParseJson(raw)
        if Type(dict) = "roAssociativeArray" then
            if dict.DoesExist("syllables") and Type(dict.syllables) = "roAssociativeArray" then syll = dict.syllables
            if dict.DoesExist("phrases") and Type(dict.phrases) = "roAssociativeArray" then phrases = dict.phrases
        end if
    end if

    ' Common aliases for v/u typing (guarded for empty/fallback dict)
    if not syll.DoesExist("lue") and syll.DoesExist("lve") and syll["lve"] <> invalid and syll["lve"] <> "" then syll["lue"] = syll["lve"]
    if not syll.DoesExist("nue") and syll.DoesExist("nve") and syll["nve"] <> invalid and syll["nve"] <> "" then syll["nue"] = syll["nve"]
    if not syll.DoesExist("nyu") and syll.DoesExist("nv") and syll["nv"] <> invalid and syll["nv"] <> "" then syll["nyu"] = syll["nv"]
    if not syll.DoesExist("nyue") and syll.DoesExist("nve") and syll["nve"] <> invalid and syll["nve"] <> "" then syll["nyue"] = syll["nve"]

    syllKeys = syll.Keys()
    phraseKeys = phrases.Keys()

    ' Precompute O(1) syllable-prefix set
    syllPrefixes = {}
    for each sk in syllKeys
        for pLen = 1 to Len(sk)
            syllPrefixes[Left(sk, pLen)] = true
        end for
    end for

    ' One-time O(P) length-bucketed prefix index for sub-millisecond keystroke lookup
    byLen = []
    for i = 0 to 32
        byLen.Push([])
    end for
    for each pk in phraseKeys
        kLen = Len(pk)
        if kLen >= 2 then
            if kLen > 32 then kLen = 32
            byLen[kLen].Push(pk)
        end if
    end for

    byP1 = {}
    byP2 = {}
    byP3 = {}
    for l = 2 to 32
        for each pk in byLen[l]
            p1 = Left(pk, 1)
            if not byP1.DoesExist(p1) then byP1[p1] = []
            if byP1[p1].Count() < 120 then byP1[p1].Push(pk)

            p2 = Left(pk, 2)
            if not byP2.DoesExist(p2) then byP2[p2] = []
            if byP2[p2].Count() < 120 then byP2[p2].Push(pk)

            if l >= 3 then
                p3 = Left(pk, 3)
                if not byP3.DoesExist(p3) then byP3[p3] = []
                byP3[p3].Push(pk)
            end if
        end for
    end for

    m._pinyinSyllables = syll
    m._pinyinPhrases = phrases
    m._pinyinSyllableKeys = syllKeys
    m._pinyinPhraseKeys = phraseKeys
    m._pinyinSyllPrefixes = syllPrefixes
    m._pinyinPhrasesByP1 = byP1
    m._pinyinPhrasesByP2 = byP2
    m._pinyinPhrasesByP3 = byP3
    m._pinyinReady = true
end sub

function PinyinNormalize(raw as String) as String
    lower = LCase(raw)
    out = ""
    n = Len(lower)
    for i = 1 to n
        ch = Mid(lower, i, 1)
        code = Asc(ch)
        if code >= 97 and code <= 122 then out = out + ch
    end for
    ' Normalize lue/nue -> lve/nve, lyu -> lv, and jv/qv/xv/yv -> ju/qu/xu/yu.
    ' Convert nyu -> nv only when n cannot be the -n coda of a preceding syllable
    ' so -n + yu/yue boundaries (shenyu, qianyu, yinyue, chuanyue, tianyu, xinyue, hanyu) stay intact.
    out = out.Replace("lue", "lve").Replace("nue", "nve").Replace("lyu", "lv")
    out = out.Replace("jv", "ju").Replace("qv", "qu").Replace("xv", "xu").Replace("yv", "yu")

    fixed = ""
    outLen = Len(out)
    scanIdx = 1
    while scanIdx <= outLen
        if scanIdx + 2 <= outLen and Mid(out, scanIdx, 3) = "nyu" then
            canBeCoda = false
            if scanIdx > 1 then
                prevCh = Mid(out, scanIdx - 1, 1)
                if prevCh = "a" or prevCh = "e" or prevCh = "i" or prevCh = "u" then canBeCoda = true
            end if
            if not canBeCoda then
                fixed = fixed + "nv"
                scanIdx = scanIdx + 3
            else
                fixed = fixed + "n"
                scanIdx = scanIdx + 1
            end if
        else
            fixed = fixed + Mid(out, scanIdx, 1)
            scanIdx = scanIdx + 1
        end if
    end while
    return fixed
end function

function PinyinCanonSeg(seg as String) as String
    if seg = "nyu" then return "nv"
    if seg = "nyue" then return "nve"
    return seg
end function

function PinyinIsSyllablePrefix(prefix as String) as Boolean
    PinyinEnsureInit()
    if prefix = "" then return false
    return m._pinyinSyllPrefixes.DoesExist(prefix)
end function

function PinyinSegment(raw as String) as Object
    PinyinEnsureInit()
    buf = PinyinNormalize(raw)
    if buf = "" then return []

    n = Len(buf)
    dpCount = []
    dpPrev = []
    for i = 0 to n
        dpCount.Push(9999)
        dpPrev.Push(-1)
    end for
    dpCount[0] = 0

    for i = 0 to n - 1
        if dpCount[i] < 9999 then
            maxLen = 6
            if n - i < maxLen then maxLen = n - i
            for sLen = maxLen to 1 step -1
                subStr = Mid(buf, i + 1, sLen)
                if m._pinyinSyllables.DoesExist(subStr) then
                    if dpCount[i] + 1 <= dpCount[i + sLen] then
                        dpCount[i + sLen] = dpCount[i] + 1
                        dpPrev[i + sLen] = i
                    end if
                end if
            end for
        end if
    end for

    bestEnd = n
    if dpCount[n] >= 9999 then
        bestEnd = 0
        for idx = n - 1 to 1 step -1
            if dpCount[idx] < 9999 and PinyinIsSyllablePrefix(Mid(buf, idx + 1)) then
                bestEnd = idx
                exit for
            end if
        end for
        if bestEnd = 0 then
            for idx = n - 1 to 1 step -1
                if dpCount[idx] < 9999 then
                    bestEnd = idx
                    exit for
                end if
            end for
        end if
    end if

    segs = []
    cur = bestEnd
    while cur > 0
        prev = dpPrev[cur]
        if prev < 0 then exit while
        segs.Unshift(Mid(buf, prev + 1, cur - prev))
        cur = prev
    end while
    if bestEnd < n then segs.Push(Mid(buf, bestEnd + 1))
    return segs
end function

function PinyinFormatSegments(raw as String) as String
    segs = PinyinSegment(raw)
    if segs.Count() = 0 then return ""
    return segs.Join("'")
end function

sub PinyinAppendArr(arr as Object, consumed as Integer, isPhrase as Boolean, maxItems as Integer, cands as Object, seen as Object)
    if Type(arr) <> "roArray" then return
    for each item in arr
        if cands.Count() >= maxItems then exit for
        if not seen.DoesExist(item) then
            seen[item] = true
            cands.Push({ text: item, consumed: consumed, isPhrase: isPhrase })
        end if
    end for
end sub

sub PinyinAppendPrefixBucket(prefix as String, normLen as Integer, maxItems as Integer, cands as Object, seen as Object)
    pLen = Len(prefix)
    if pLen = 0 or cands.Count() >= maxItems then return
    bucket = []
    if pLen = 1 and m._pinyinPhrasesByP1.DoesExist(prefix) then
        bucket = m._pinyinPhrasesByP1[prefix]
    else if pLen = 2 and m._pinyinPhrasesByP2.DoesExist(prefix) then
        bucket = m._pinyinPhrasesByP2[prefix]
    else if pLen >= 3 then
        p3 = Left(prefix, 3)
        if m._pinyinPhrasesByP3.DoesExist(p3) then bucket = m._pinyinPhrasesByP3[p3]
    end if
    for each pk in bucket
        if Len(pk) > pLen and Left(pk, pLen) = prefix then
            PinyinAppendArr(m._pinyinPhrases[pk], normLen, true, maxItems, cands, seen)
            if cands.Count() >= maxItems then exit for
        end if
    end for
end sub

function PinyinLookupCandidates(buffer as String, maxItems = 60 as Integer) as Object
    PinyinEnsureInit()
    norm = PinyinNormalize(buffer)
    if norm = "" then return { buffer: "", pinyinDisplay: "", segmented: "", candidates: [] }

    segs = PinyinSegment(norm)
    segStr = segs.Join("'")
    cands = []
    seen = {}
    normLen = Len(norm)
    canonNorm = ""
    for each s in segs
        canonNorm = canonNorm + PinyinCanonSeg(s)
    end for
    preferSingleCharsFirst = (segs.Count() <= 1 and m._pinyinSyllables.DoesExist(norm))

    ' 1. Exact phrase match on full buffer
    if m._pinyinPhrases.DoesExist(norm) then PinyinAppendArr(m._pinyinPhrases[norm], normLen, true, maxItems, cands, seen)
    if canonNorm <> norm and m._pinyinPhrases.DoesExist(canonNorm) then PinyinAppendArr(m._pinyinPhrases[canonNorm], normLen, true, maxItems, cands, seen)

    ' When exact 1-syllable (e.g. "yi", "shi", "fu"), prioritize single chars before multi-syllable prefix phrases
    if preferSingleCharsFirst and segs.Count() > 0 and m._pinyinSyllables.DoesExist(segs[0]) then
        chars = m._pinyinSyllables[segs[0]]
        firstLen = Len(segs[0])
        for ci = 1 to Len(chars)
            if cands.Count() >= maxItems then exit for
            ch = Mid(chars, ci, 1)
            if not seen.DoesExist(ch) then
                seen[ch] = true
                cands.Push({ text: ch, consumed: firstLen, isPhrase: false })
            end if
        end for
    end if

    ' 2. Bucketed prefix phrase matches (pre-sorted shortest key length first)
    PinyinAppendPrefixBucket(norm, normLen, maxItems, cands, seen)
    if canonNorm <> norm and cands.Count() < maxItems then PinyinAppendPrefixBucket(canonNorm, normLen, maxItems, cands, seen)

    ' 3. Sub-phrase matches + greedy multi-syllable composition
    fullSegs = []
    for each s in segs
        if m._pinyinSyllables.DoesExist(s) then
            fullSegs.Push(s)
        else
            exit for
        end if
    end for

    if fullSegs.Count() >= 2 then
        for k = fullSegs.Count() to 2 step -1
            subKey = ""
            subCanon = ""
            for idx = 0 to k - 1
                subKey = subKey + fullSegs[idx]
                subCanon = subCanon + PinyinCanonSeg(fullSegs[idx])
            end for
            if subKey <> norm and m._pinyinPhrases.DoesExist(subKey) then PinyinAppendArr(m._pinyinPhrases[subKey], Len(subKey), true, maxItems, cands, seen)
            if subCanon <> subKey and subCanon <> canonNorm and m._pinyinPhrases.DoesExist(subCanon) then PinyinAppendArr(m._pinyinPhrases[subCanon], Len(subKey), true, maxItems, cands, seen)
        end for

        compText = ""
        compConsumed = 0
        segIdx = 0
        while segIdx < fullSegs.Count()
            matchedChunk = false
            maxSpan = 4
            if fullSegs.Count() - segIdx < maxSpan then maxSpan = fullSegs.Count() - segIdx
            for span = maxSpan to 2 step -1
                chunkKey = ""
                chunkCanon = ""
                for sIdx = segIdx to segIdx + span - 1
                    chunkKey = chunkKey + fullSegs[sIdx]
                    chunkCanon = chunkCanon + PinyinCanonSeg(fullSegs[sIdx])
                end for
                matchedKey = ""
                if m._pinyinPhrases.DoesExist(chunkKey) then
                    matchedKey = chunkKey
                else if chunkCanon <> chunkKey and m._pinyinPhrases.DoesExist(chunkCanon) then
                    matchedKey = chunkCanon
                end if
                if matchedKey <> "" and Type(m._pinyinPhrases[matchedKey]) = "roArray" and m._pinyinPhrases[matchedKey].Count() > 0 then
                    compText = compText + m._pinyinPhrases[matchedKey][0]
                    compConsumed = compConsumed + Len(chunkKey)
                    segIdx = segIdx + span
                    matchedChunk = true
                    exit for
                end if
            end for
            if not matchedChunk then
                syllStr = m._pinyinSyllables[fullSegs[segIdx]]
                if syllStr <> invalid and syllStr <> "" then compText = compText + Left(syllStr, 1)
                compConsumed = compConsumed + Len(fullSegs[segIdx])
                segIdx = segIdx + 1
            end if
        end while
        if Len(compText) >= 2 and not seen.DoesExist(compText) and cands.Count() < maxItems then
            seen[compText] = true
            cands.Push({ text: compText, consumed: compConsumed, isPhrase: true })
        end if
    end if

    ' 4. Single-character fallback for first syllable (or partial prefix syllables)
    if not preferSingleCharsFirst and segs.Count() > 0 then
        firstSeg = segs[0]
        if m._pinyinSyllables.DoesExist(firstSeg) then
            chars = m._pinyinSyllables[firstSeg]
            firstLen = Len(firstSeg)
            for ci = 1 to Len(chars)
                if cands.Count() >= maxItems then exit for
                ch = Mid(chars, ci, 1)
                if not seen.DoesExist(ch) then
                    seen[ch] = true
                    cands.Push({ text: ch, consumed: firstLen, isPhrase: false })
                end if
            end for
        else
            fLen = Len(firstSeg)
            for each sk in m._pinyinSyllableKeys
                if Len(sk) >= fLen and Left(sk, fLen) = firstSeg then
                    chars = m._pinyinSyllables[sk]
                    takeMax = 4
                    if Len(chars) < takeMax then takeMax = Len(chars)
                    for ci = 1 to takeMax
                        if cands.Count() >= maxItems then exit for
                        ch = Mid(chars, ci, 1)
                        if not seen.DoesExist(ch) then
                            seen[ch] = true
                            cands.Push({ text: ch, consumed: normLen, isPhrase: false })
                        end if
                    end for
                    if cands.Count() >= maxItems then exit for
                end if
            end for
        end if
    end if

    return { buffer: norm, pinyinDisplay: segStr, segmented: segStr, candidates: cands }
end function

function PinyinGetPage(candidates as Object, page as Integer, pageSize = 6 as Integer) as Object
    arr = candidates
    if Type(candidates) = "roAssociativeArray" and candidates.DoesExist("candidates") then arr = candidates.candidates
    if arr = invalid or Type(arr) <> "roArray" then return { items: [], page: 0, totalPages: 1 }
    if pageSize <= 0 then pageSize = 6
    total = arr.Count()
    if total = 0 then return { items: [], page: 0, totalPages: 1 }
    totalPages = Int((total + pageSize - 1) / pageSize)
    safePage = page
    if safePage < 0 then safePage = 0
    if safePage >= totalPages then safePage = totalPages - 1
    startIdx = safePage * pageSize
    endIdx = startIdx + pageSize - 1
    if endIdx >= total then endIdx = total - 1
    items = []
    for i = startIdx to endIdx
        items.Push(arr[i])
    end for
    return { items: items, page: safePage, totalPages: totalPages }
end function

function PinyinConsumeCandidate(buffer as String, cand as Dynamic) as String
    norm = PinyinNormalize(buffer)
    if norm = "" then return ""
    consumed = 0
    if Type(cand) = "roAssociativeArray" and cand.DoesExist("consumed") then consumed = cand.consumed
    if consumed <= 0 or consumed >= Len(norm) then return ""
    return Mid(norm, consumed + 1)
end function
