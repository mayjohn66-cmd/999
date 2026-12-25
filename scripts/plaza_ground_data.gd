extends RefCounted

# tools/build_walkmap.py가 구운 파일. 손으로 고치지 않는다.
const CELL := 0.25
const ORIGIN := Vector2(-26.0, -25.0)
const SIZE := Vector2i(208, 168)
const BYTES := 34944
const DATA := (
	"eNrt3btu2zAUBmC+gWEkMZAzCOrSrWieIH2CGO3QTu2YKXn/ubYoSrzKpMXLkf3/QFCptuLPRyJFU3YsBIIgCIIgCJKQnZnHXNldm5XOtGd/xdNKq24+Z9r94YQTzi07EzaJ6Zf2Zh4zJsW538MJJ5" +
	"xwwlnNeZgfy78IJ5zhHGLT2JmS+3bm11/nfJqSsqgFzo05h6x3Jp+AazrnxQOccMIJZx6ne+v5sb/IwJniDNzKbr9v3KkfFU+MnW6BN+IcWtRJpBrXLdSzxOtiOEs47RNoxGmWqdPJdpxa059Osagn" +
	"nBWcbqLG2eOEBStn6BfCebfOEvPe+Z1p7yvI7YzuAOCE8w6d2VNjHqxJ4IQTzrtxPqjcrvOhSW6gns9DmDu/Dul75s5vQ+CEE841TmmFM34QAieccMIJJ5xwwgknnHjdASect+TcyjzYZuYVNzRPe2" +
	"lTzHvf1X6vPxTB9Tg4Szj7i3leDB9n6OFpCH+nSHSuQ192EpkP252JLJ3U2aEBz8vZecPXSR1NOa2yc5Jq2kTjoSoPhFJO//ZkN5OpNWtOT1PfklM0dVInux/dSR5odaev4zlF7z/dJ9PQaYkNJ4t6" +
	"Tkgji/UUuZwR74TVnESXnFSoniudVnsnF1rfOe/1uUf3OKl1PSfnPKq8WM82Tovp9vOusyvm9PcCplPbv4vO689H0Z8yCTq1cpLldJk0jOyqOrvZOf3rqaddznEEWt05taGAUw3p9Ho2cp4VYacSjv" +
	"Wklk75Q7NT/afWv07OYWm1M3I8bx6ftlOYzvk4buDU27vPaSplVYfndtV4PpeThLHfe9H7xijzqTZxPiSf0zw+L6aqs9P6HVXQMs6YQfL4EfdIp2jm1H4zS+f3MS8yatVyCs0pijmX7vLyogunNdOp" +
	"zRXydRrM5s4fMuydrzILTvI59ZegLr+W07y/mj7WnVr/X9Yp3mSOMuPam73hKHLau1bqws6jLlQrR7WhdcnA6T+1Q7fs8ek4f/1McVJt5z+Z4/HP74BzHr7b43kJreP8K3NeFCLoVCclFs739yQn5X" +
	"KGPrIu/7j0h8znkA+V0H63521ETufiH8H+9Cbg9F03hBNO3k4SgZd2fJzzPFjp/nO1U83ZcHLSwsHIz6nN23B1quFRO6d29gw4T2vTKI6x072uvcw83ZoyAxuO/Do/v9P+rj/nHUAx7xjqF74vMNnp" +
	"zefidxLGOkUtp3thU03f9KzqGX7nXFz/mezctQucVZ07LtmK86r9jyAIgiAIcsf5D0pzi6c=")
