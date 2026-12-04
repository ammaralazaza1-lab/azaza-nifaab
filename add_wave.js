const fs = require('fs');
let html = fs.readFileSync('views/index.ejs', 'utf8');

const waveCss = `
        .speaking-wave-box {
            display: inline-flex;
            align-items: center;
            justify-content: center;
            gap: 2px;
            height: 14px;
            margin: 2px auto 3px;
        }
        .wave-bar {
            width: 3px;
            height: 5px;
            background: #6ef2be;
            border-radius: 2px;
            animation: wavePulse 0.75s ease-in-out infinite;
        }
        .wave-bar:nth-child(2) { animation-delay: 0.15s; background: var(--gold); }
        .wave-bar:nth-child(3) { animation-delay: 0.3s; }
        .wave-bar:nth-child(4) { animation-delay: 0.45s; background: var(--gold); }
        @keyframes wavePulse {
            0%, 100% { height: 4px; opacity: 0.55; }
            50% { height: 14px; opacity: 1; }
        }
        .mic-slot-card.active-speaker {
            border-color: #6ef2be;
            box-shadow: 0 0 10px rgba(24, 165, 114, 0.55);
        }
`;

if (!html.includes('speaking-wave-box')) {
  html = html.replace('</style>', waveCss + '\n    </style>');
}

html = html.replace(
  'const isMine = mic.holder === currentUser;',
  'const isMine = mic.holder === currentUser;\n                const isSpeakingNow = Boolean(mic.holder && !mic.locked && !mic.muted);'
);

html = html.replace(
  "mic.holder ? 'occupied' : '',",
  "mic.holder ? 'occupied' : '',\n                    isSpeakingNow ? 'active-speaker' : '',"
);

html = html.replace(
  '<div class="mic-holder-name">${mic.locked ? \'مقفل\' : shortHolder}</div>',
  '<div class="mic-holder-name">${mic.locked ? \'مقفل\' : shortHolder}</div>\n                        ${isSpeakingNow ? \'<div class="speaking-wave-box" title="يتحدث الآن"><span class="wave-bar"></span><span class="wave-bar"></span><span class="wave-bar"></span><span class="wave-bar"></span></div>\' : \'\'}'
);

html = html.replace(
  'stageSpeaker.textContent = `المتحدث: ${activeMic.holder}`;',
  'stageSpeaker.innerHTML = `المتحدث: ${activeMic.holder} <span class="speaking-wave-box" style="vertical-align:middle;"><span class="wave-bar"></span><span class="wave-bar"></span><span class="wave-bar"></span><span class="wave-bar"></span></span>`;'
);

fs.writeFileSync('views/index.ejs', html, 'utf8');
console.log('WAVE_ADDED_OK');
