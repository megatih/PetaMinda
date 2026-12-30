import Foundation
import MindaCore

extension WebPage {
    static func styles(_ options: WebOptions) throws -> String {
        func allowed(_ value: String) -> Bool {
            (1...256).contains(value.utf8.count)
                && value.unicodeScalars.allSatisfy {
                    CharacterSet.alphanumerics.contains($0) || " ._-".unicodeScalars.contains($0)
                }
        }
        guard options.accent.first == "#", options.accent.utf8.count == 7,
            options.accent.dropFirst().allSatisfy(\.isHexDigit), allowed(options.headingFont),
            allowed(options.bodyFont)
        else { throw MapError.invalidFile }
        return """
            :root{--accent:\(options.accent);--ink:#182936;--soft:#48616c;--line:#d9e1e2;
              --heading:'\(options.headingFont)',system-ui,sans-serif}
            *{box-sizing:border-box}
            body{max-width:76rem;margin:auto;padding:2.4rem clamp(1.2rem,5vw,4.4rem);color:var(--ink);
              background:white;font:1.05rem/1.55 '\(options.bodyFont)',system-ui,sans-serif;overflow-wrap:anywhere}
            a{color:var(--ink);text-decoration-color:var(--accent);text-underline-offset:.22em}
            a:hover{text-decoration-thickness:2px}
            :focus-visible{outline:3px solid var(--ink);outline-offset:4px;border-radius:3px}
            .skip{position:absolute;left:-500rem}.skip:focus{position:static}
            .count,h2{font:700 .79rem/1.4 var(--heading);color:var(--soft);letter-spacing:.1em;text-transform:uppercase}
            header{border-top:5px solid var(--accent);padding-top:1.4rem}
            h1{letter-spacing:-.035em;font:700 clamp(2.2rem,5vw,4rem)/1.06 var(--heading);margin:.6rem 0 1.6rem}
            figure{margin:1rem 0 1.5rem}img{display:block;max-width:100%;height:auto;object-fit:contain}
            .picture img{max-height:24rem}.overview img{max-height:70vh;margin:auto}
            .spread{display:grid;grid-template-columns:minmax(12rem,27%) minmax(0,1fr);gap:clamp(1.5rem,4vw,4rem)}
            nav{align-self:start;position:sticky;top:1rem;max-height:92vh;overflow:auto;padding:.7rem .6rem}
            nav ol{padding:0;list-style:none;margin:.5rem 0;font-size:.94rem}
            nav a{display:block;text-decoration:none;padding:.24rem 0}nav a:hover{text-decoration:underline}
            nav li:not(.l1){padding-left:1rem}nav .l1{margin-top:.54rem;font-weight:bold}
            nav span,main span{font-size:.78em;color:var(--soft);font-weight:500;font-variant-numeric:tabular-nums;margin-right:.32em}
            main{min-width:0}details,.leaf{scroll-margin-top:1.5rem}
            main>details,main>.leaf{border-top:1px solid var(--line);padding:.9rem 0}
            details>details,details>.leaf{margin-left:1.22rem;padding:.28rem 0}
            summary{cursor:pointer;font:600 1.1rem/1.45 var(--heading);padding:.14rem 0}
            summary::marker{color:var(--accent)}main>details>summary,main>.leaf{font:700 1.43rem/1.4 var(--heading)}
            .note{white-space:pre-wrap;color:var(--soft);margin:.44rem 0 1.2rem}
            details p,details figure{margin-left:1.25rem!important}
            .link{font-size:.95rem;margin:.38rem 0 1rem}
            :target:is(details,.leaf){border-left:4px solid var(--accent);padding-left:.7rem}
            footer{border-top:1px solid var(--line);margin-top:2rem;padding:1.2rem 0;text-align:right;font-size:.94rem}
            @media(max-width:45rem){.spread{display:block}nav{position:static;max-height:none;padding:.4rem 0 1rem}
              details>details,details>.leaf{margin-left:.72rem}body{padding-top:1.2rem}}
            @media print{body{padding:0;font-size:10pt}.spread{display:block}nav,footer,.skip{display:none}
              details::details-content{content-visibility:visible;display:block}
              summary{break-after:avoid}img{break-inside:avoid}.overview img{max-height:40vh}}
            """
    }
}
