port module Main exposing (main)

import Browser
import Flowers.Brand as Brand
import Flowers.Button as Button
import Flowers.Choice as Choice
import Flowers.Field as Field
import Flowers.InstallHint as InstallHint
import Flowers.LetterCard as LetterCard
import Flowers.SectionNav as SectionNav
import Flowers.TopBar as TopBar
import Flowers.WaxSeal as WaxSeal
import Flowers.Welcome as FlowersWelcome
import Html exposing (Html, details, div, form, h1, h2, img, label, p, span, strong, summary, text)
import Html.Attributes exposing (alt, attribute, class, disabled, for, id, placeholder, readonly, rows, src, type_, value)
import Html.Events exposing (onClick, onInput, onSubmit)
import Json.Decode as D
import Json.Encode as E
import Task
import Time


port themeChanged : String -> Cmd msg
port navigateHash : String -> Cmd msg
port hashChanged : (String -> msg) -> Sub msg
port initializeIdentity : E.Value -> Cmd msg
port identityLoaded : (E.Value -> msg) -> Sub msg
port createOffer : () -> Cmd msg
port offerCreated : (E.Value -> msg) -> Sub msg
port acceptOffer : String -> Cmd msg
port answerCreated : (E.Value -> msg) -> Sub msg
port setRemoteAnswer : String -> Cmd msg
port setTailscaleAddress : String -> Cmd msg
port tailscaleAddressLoaded : (E.Value -> msg) -> Sub msg
port connectionStatus : (E.Value -> msg) -> Sub msg
port prepareEnvelope : E.Value -> Cmd msg
port envelopeSent : (E.Value -> msg) -> Sub msg
port envelopeReceived : (E.Value -> msg) -> Sub msg
port decryptEnvelope : String -> Cmd msg
port letterDecrypted : (E.Value -> msg) -> Sub msg
port bridgeError : (E.Value -> msg) -> Sub msg
port copyText : String -> Cmd msg
port debugLog : (E.Value -> msg) -> Sub msg
port saveDraft : E.Value -> Cmd msg
port saveContact : E.Value -> Cmd msg
port deleteContact : String -> Cmd msg
port stateLoaded : (E.Value -> msg) -> Sub msg
port exportIdentity : () -> Cmd msg
port identityExported : (E.Value -> msg) -> Sub msg
port importIdentity : String -> Cmd msg
port downloadIdentity : String -> Cmd msg
port importIdentityFile : () -> Cmd msg
port identityFileLoaded : (E.Value -> msg) -> Sub msg
port archiveOutbox : () -> Cmd msg
port archiveSent : () -> Cmd msg
port restoreOutbox : String -> Cmd msg
port deleteArchivedOutbox : String -> Cmd msg
port restoreSent : String -> Cmd msg
port deleteArchivedSent : String -> Cmd msg
port resetConnection : () -> Cmd msg
port retryEnvelope : String -> Cmd msg
port outboxUpdated : (E.Value -> msg) -> Sub msg
port connectivityChanged : (Bool -> msg) -> Sub msg
port installOffered : (() -> msg) -> Sub msg
port installAccepted : (() -> msg) -> Sub msg
port acceptInstall : () -> Cmd msg
port dismissInstall : () -> Cmd msg
port requestShareLink : E.Value -> Cmd msg
port shareLinkReady : (E.Value -> msg) -> Sub msg
port decodeShareText : E.Value -> Cmd msg
port shareTextDecoded : (E.Value -> msg) -> Sub msg
port shareWithFriend : String -> Cmd msg


type alias Flags =
    { location : String
    , theme : String
    , now : Int
    , tzOffset : Int
    , tzEras : List { start : Int, offset : Int }
    , online : Bool
    , installDismissed : Bool
    , canShare : Bool
    }


type alias Letter =
    { id : String
    , from : String
    , subject : String
    , body : String
    , releaseRound : Int
    , sentAt : String
    , receivedAt : String
    }


type alias SealedLetter =
    { raw : String
    , from : String
    , releaseRound : Int
    , receivedAt : String
    }


type alias SentLetter =
    { id : String
    , to : String
    , subject : String
    , body : String
    , releaseRound : Int
    , sentAt : String
    , status : String
    , sentAtLocal : String
    }


type alias OutboxItem =
    { id : String
    , subject : String
    , recipient : String
    , recipientName : String
    , status : String
    , envelope : String
    , createdAt : String
    , error : String
    }


type alias Contact =
    { name : String
    , address : String
    }


type alias Draft =
    { recipient : String
    , subject : String
    , body : String
    , releaseHours : String
    , releaseSeconds : String
    , releaseChoice : String
    }


type alias Notice =
    { text : String
    , tone : NoticeTone
    }


type NoticeTone
    = Success
    | Error
    | Info


type alias Problems =
    { recipient : String
    , subject : String
    , body : String
    }


type alias Delay =
    { hours : Float
    , seconds : Float
    }


type Phase
    = Booting
    | Welcome
    | Ready


type Page
    = Desk
    | Pair
    | Compose
    | Inbox
    | Outbox
    | Sent
    | Help


type PairStep
    = ChooseRole
    | InvitePrepare
    | InviteSend
    | InviteAnswer
    | JoinPrepare
    | JoinSend


type ShareIntent
    = NoShareIntent
    | PrefillShare
    | AcceptShare
    | ConnectShare


type ReleaseChoice
    = TomorrowMorning
    | FewDays
    | NextWeek
    | CustomDay String
    | TestSecond


type alias Model =
    { location : String
    , page : Page
    , phase : Phase
    , theme : String
    , dev : Bool
    , zone : Time.Zone
    , now : Time.Posix
    , name : String
    , address : String
    , submitting : Bool
    , nameError : String
    , pairStep : PairStep
    , createdInvitation : String
    , pastedInvitation : String
    , createdAnswer : String
    , pastedAnswer : String
    , invitationFromLink : Bool
    , strayAnswer : Bool
    , readingShare : Bool
    , preparingOffer : Bool
    , joining : Bool
    , shareUrl : String
    , shareQr : String
    , shareReady : Bool
    , shareIntent : ShareIntent
    , shareNonce : Int
    , canShare : Bool
    , pairInviteError : String
    , pairAnswerError : String
    , connectionStatus : String
    , iceDetails : String
    , tailscaleAddress : String
    , viaTailscale : Bool
    , showDetails : Bool
    , moreOpen : Bool
    , copied : String
    , notice : Maybe Notice
    , friendName : String
    , contactError : String
    , recipient : String
    , subject : String
    , body : String
    , releaseChoice : ReleaseChoice
    , composeTried : Bool
    , openDateError : String
    , inbox : List Letter
    , sealed : List SealedLetter
    , openingKey : String
    , contacts : List Contact
    , drafts : List Draft
    , identityBackup : String
    , importBackup : String
    , outbox : List OutboxItem
    , sent : List SentLetter
    , archivedOutbox : List OutboxItem
    , archivedSent : List SentLetter
    , confirmation : Maybe String
    , debugLogs : List String
    , online : Bool
    , installOffer : Bool
    , installDismissed : Bool
    }


type Msg
    = ToggleTheme
    | Go Page
    | HashChanged String
    | GotNow Time.Posix
    | DismissNotice
    | ToggleDetails
    | ToggleMore
    | SubmitWelcome
    | NameChanged String
    | SaveIdentity
    | IdentityResult D.Value
    | CopyAddress
    | CopyInvitation
    | CopyAnswer
    | CopyBackup
    | BeginInvite
    | BeginJoin
    | BackToRoles
    | NotNow
    | ShowAnswerStep
    | BackToInvitation
    | UseDifferentInvitation
    | UseDifferentAnswer
    | PastedInvitationChanged String
    | PastedAnswerChanged String
    | CopyShareLink
    | ShareLink
    | ShareLinkReady D.Value
    | ShareTextDecoded D.Value
    | CreateOffer
    | OfferResult D.Value
    | AcceptOffer
    | AnswerResult D.Value
    | SetRemoteAnswer
    | TailscaleAddressChanged String
    | TailscaleAddressLoaded D.Value
    | ConnectionResult D.Value
    | ResetConnection
    | FriendNameChanged String
    | RecipientChanged String
    | SubjectChanged String
    | BodyChanged String
    | ChooseRelease ReleaseChoice
    | CustomDateChanged String
    | PrepareEnvelope
    | SendPrepared Time.Posix
    | EnvelopeSentResult D.Value
    | EnvelopeReceivedResult D.Value
    | OpenSealed String
    | LetterDecryptedResult D.Value
    | BridgeErrorResult D.Value
    | DebugLogResult D.Value
    | ClearDebugLog
    | RetryEnvelope String
    | SaveDraft
    | AddRecipientContact
    | SelectContact String
    | StateLoadedResult D.Value
    | ExportIdentity
    | IdentityExportedResult D.Value
    | ImportIdentityChanged String
    | RequestIdentityRestore
    | ImportIdentityFile
    | IdentityFileLoadedResult D.Value
    | RequestOutboxArchive
    | RequestSentArchive
    | CancelConfirmation
    | ConfirmAction
    | DownloadIdentity
    | RestoreOutbox String
    | DeleteArchivedOutbox String
    | RestoreSent String
    | DeleteArchivedSent String
    | ConnectivityChanged Bool
    | InstallOffered
    | InstallAccepted
    | AcceptInstall
    | DismissInstall


main : Program Flags Model Msg
main =
    Browser.element
        { init = init
        , view = view
        , update = update
        , subscriptions = subscriptions
        }


init : Flags -> ( Model, Cmd Msg )
init flags =
    ( { location = flags.location
      , page = pageFromHash flags.location
      , phase = Booting
      , theme = if flags.theme == "light" then "light" else "dark"
      , dev = String.contains "dev=1" flags.location
      , zone = Time.customZone flags.tzOffset (List.reverse (List.sortBy .start flags.tzEras))
      , now = Time.millisToPosix flags.now
      , name = ""
      , address = ""
      , submitting = False
      , nameError = ""
      , pairStep = initialPairStep flags.location
      , createdInvitation = ""
      , pastedInvitation = ""
      , createdAnswer = ""
      , pastedAnswer = ""
      , invitationFromLink = False
      , strayAnswer = False
      , readingShare = isShareText flags.location
      , preparingOffer = False
      , joining = False
      , shareUrl = ""
      , shareQr = ""
      , shareReady = False
      , shareIntent =
            if isShareText flags.location then
                PrefillShare
            else
                NoShareIntent
      , shareNonce =
            if isShareText flags.location then
                1
            else
                0
      , canShare = flags.canShare
      , pairInviteError = ""
      , pairAnswerError = ""
      , connectionStatus = "Disconnected"
      , iceDetails = ""
      , tailscaleAddress = ""
      , viaTailscale = False
      , showDetails = False
      , moreOpen = False
      , copied = ""
      , notice = Nothing
      , friendName = ""
      , contactError = ""
      , recipient = ""
      , subject = ""
      , body = ""
      , releaseChoice = TomorrowMorning
      , composeTried = False
      , openDateError = ""
      , inbox = []
      , sealed = []
      , openingKey = ""
      , contacts = []
      , drafts = []
      , identityBackup = ""
      , importBackup = ""
      , outbox = []
      , sent = []
      , archivedOutbox = []
      , archivedSent = []
      , confirmation = Nothing
      , debugLogs = []
      , online = flags.online
      , installOffer = False
      , installDismissed = flags.installDismissed
      }
    , Cmd.batch
        [ initializeIdentity (E.object [ ( "name", E.string "" ) ])
        , Task.perform GotNow Time.now
        , if isShareText flags.location then
            decodeShareText (decodeRequest 1 flags.location)
          else
            Cmd.none
        ]
    )


subscriptions : Model -> Sub Msg
subscriptions _ =
    Sub.batch
        [ Time.every 10000 GotNow
        , identityLoaded IdentityResult
        , offerCreated OfferResult
        , answerCreated AnswerResult
        , connectionStatus ConnectionResult
        , tailscaleAddressLoaded TailscaleAddressLoaded
        , envelopeSent EnvelopeSentResult
        , envelopeReceived EnvelopeReceivedResult
        , letterDecrypted LetterDecryptedResult
        , bridgeError BridgeErrorResult
        , debugLog DebugLogResult
        , stateLoaded StateLoadedResult
        , identityExported IdentityExportedResult
        , outboxUpdated StateLoadedResult
        , identityFileLoaded IdentityFileLoadedResult
        , hashChanged HashChanged
        , connectivityChanged ConnectivityChanged
        , installOffered (\_ -> InstallOffered)
        , installAccepted (\_ -> InstallAccepted)
        , shareLinkReady ShareLinkReady
        , shareTextDecoded ShareTextDecoded
        ]


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case msg of
        ToggleTheme ->
            let
                nextTheme =
                    if model.theme == "dark" then
                        "light"
                    else
                        "dark"
            in
            ( { model | theme = nextTheme }, themeChanged nextTheme )

        Go page ->
            ( { model | page = page, moreOpen = False }
            , Cmd.batch
                [ if model.phase == Ready then
                    navigateHash (hashFor page)
                  else
                    Cmd.none
                , Task.perform GotNow Time.now
                ]
            )

        HashChanged hash ->
            if isShareText hash then
                let
                    ( next, cmd ) =
                        askDecode model PrefillShare hash
                in
                ( { next | page = Pair, readingShare = True }, cmd )
            else if model.phase /= Ready then
                ( model, Cmd.none )
            else
                ( { model | page = pageFromHash hash }, Cmd.none )

        GotNow now ->
            ( { model | now = now }, Cmd.none )

        DismissNotice ->
            ( { model | notice = Nothing }, Cmd.none )

        ToggleDetails ->
            ( { model | showDetails = not model.showDetails }, Cmd.none )

        ToggleMore ->
            ( { model | moreOpen = not model.moreOpen }, Cmd.none )

        SubmitWelcome ->
            if model.submitting then
                ( model, Cmd.none )
            else
                let
                    trimmed =
                        String.trim model.name
                in
                if trimmed == "" then
                    ( { model | nameError = "Tell your friend what to call you." }, Cmd.none )
                else
                    ( { model | name = trimmed, nameError = "", submitting = True }
                    , initializeIdentity (E.object [ ( "name", E.string trimmed ) ])
                    )

        NameChanged value ->
            ( { model | name = value, nameError = "" }, Cmd.none )

        SaveIdentity ->
            let
                trimmed =
                    String.trim model.name
            in
            if trimmed == "" then
                ( { model | nameError = "Tell your friend what to call you." }, Cmd.none )
            else
                ( { model | name = trimmed, nameError = "", notice = Just (Notice "Name saved" Success) }
                , initializeIdentity (E.object [ ( "name", E.string trimmed ) ])
                )

        IdentityResult value ->
            case
                D.decodeValue
                    (D.map3 (\address name needsWelcome -> ( address, name, needsWelcome ))
                        (D.field "address" D.string)
                        (D.field "name" D.string)
                        (D.oneOf [ D.field "welcome" D.bool, D.succeed False ])
                    )
                    value
            of
                Ok ( _, _, True ) ->
                    ( { model | phase = Welcome, submitting = False }, Cmd.none )

                Ok ( "", _, _ ) ->
                    ( { model | phase = Welcome, submitting = False }, Cmd.none )

                Ok ( address, name, _ ) ->
                    ( { model
                        | phase = Ready
                        , submitting = False
                        , address = address
                        , name = name
                        , nameError = ""
                      }
                    , Cmd.none
                    )

                Err _ ->
                    ( { model
                        | phase =
                            if model.phase == Booting then
                                Welcome
                            else
                                model.phase
                        , submitting = False
                      }
                    , Cmd.none
                    )

        CopyAddress ->
            ( { model | copied = "address", notice = Just (Notice "Letter address copied" Success) }
            , copyText model.address
            )

        CopyInvitation ->
            if model.createdInvitation == "" then
                ( model, Cmd.none )
            else
                ( { model | copied = "invitation", notice = Just (Notice "Invitation copied" Success) }
                , copyText model.createdInvitation
                )

        CopyAnswer ->
            if model.createdAnswer == "" then
                ( model, Cmd.none )
            else
                ( { model | copied = "answer", notice = Just (Notice "Answer copied" Success) }
                , copyText model.createdAnswer
                )

        CopyBackup ->
            ( { model | copied = "backup", notice = Just (Notice "Backup copied" Success) }
            , copyText model.identityBackup
            )

        BeginInvite ->
            ( { model | pairStep = InvitePrepare, pairInviteError = "", strayAnswer = False }, Cmd.none )

        BeginJoin ->
            ( { model | pairStep = JoinPrepare, pairInviteError = "" }, Cmd.none )

        BackToRoles ->
            ( { model
                | pairStep = ChooseRole
                , pairInviteError = ""
                , pairAnswerError = ""
                , strayAnswer = False
                , readingShare = False
                , shareNonce = model.shareNonce + 1
                , shareIntent =
                    if model.shareIntent == PrefillShare then
                        NoShareIntent
                    else
                        model.shareIntent
              }
            , Cmd.none
            )

        NotNow ->
            ( { model
                | pairStep = ChooseRole
                , pastedInvitation = ""
                , invitationFromLink = False
                , pairInviteError = ""
                , strayAnswer = False
                , readingShare = False
                , shareNonce = model.shareNonce + 1
                , shareIntent = NoShareIntent
              }
            , Cmd.none
            )

        ShowAnswerStep ->
            ( { model | pairStep = InviteAnswer, pairAnswerError = "" }, Cmd.none )

        BackToInvitation ->
            ( { model | pairStep = InviteSend, pairAnswerError = "" }, Cmd.none )

        UseDifferentInvitation ->
            ( { model | pastedInvitation = "", invitationFromLink = False, pairInviteError = "" }, Cmd.none )

        UseDifferentAnswer ->
            ( { model | pastedAnswer = "", pairAnswerError = "" }, Cmd.none )

        PastedInvitationChanged value ->
            ( { model | pastedInvitation = value, invitationFromLink = False, pairInviteError = "" }, Cmd.none )

        PastedAnswerChanged value ->
            ( { model | pastedAnswer = value, pairAnswerError = "" }, Cmd.none )

        CreateOffer ->
            if not model.online then
                ( { model | notice = Just (Notice friendNeedsConnection Info) }, Cmd.none )
            else if model.preparingOffer then
                ( model, Cmd.none )
            else
                ( { model | preparingOffer = True }, createOffer () )

        OfferResult value ->
            case D.decodeValue (D.field "sdp" D.string) value of
                Ok sdp ->
                    ( { model
                        | createdInvitation = sdp
                        , pairStep = InviteSend
                        , connectionStatus = "Waiting for your friend…"
                        , copied = ""
                        , shareUrl = ""
                        , shareQr = ""
                        , shareReady = False
                        , preparingOffer = False
                      }
                    , requestShareLink (shareRequest "invitation" sdp)
                    )

                Err _ ->
                    ( { model | preparingOffer = False }, Cmd.none )

        AcceptOffer ->
            let
                invitation =
                    String.trim model.pastedInvitation
            in
            if invitation == "" then
                ( { model | pairInviteError = "The invitation is not here yet." }, Cmd.none )
            else if not model.online then
                ( { model | notice = Just (Notice friendNeedsConnection Info) }, Cmd.none )
            else if model.joining then
                ( model, Cmd.none )
            else if isShareText invitation then
                let
                    ( next, cmd ) =
                        askDecode model AcceptShare invitation
                in
                ( { next | pairInviteError = "", joining = True }, cmd )
            else
                ( { model | pairInviteError = "", joining = True }
                , acceptOffer invitation
                )

        AnswerResult value ->
            case D.decodeValue (D.field "sdp" D.string) value of
                Ok sdp ->
                    ( { model
                        | createdAnswer = sdp
                        , pairStep = JoinSend
                        , connectionStatus = "Waiting for your friend…"
                        , copied = ""
                        , shareUrl = ""
                        , shareQr = ""
                        , shareReady = False
                        , joining = False
                      }
                    , requestShareLink (shareRequest "answer" sdp)
                    )

                Err _ ->
                    ( { model | joining = False }, Cmd.none )

        SetRemoteAnswer ->
            let
                answer =
                    String.trim model.pastedAnswer
            in
            if answer == "" then
                ( { model | pairAnswerError = "The answer is not here yet." }, Cmd.none )
            else if model.createdInvitation == "" then
                ( { model | pairAnswerError = "This answer fits the desk that created the invitation." }, Cmd.none )
            else if not model.online then
                ( { model | notice = Just (Notice friendNeedsConnection Info) }, Cmd.none )
            else if isShareText answer then
                let
                    ( next, cmd ) =
                        askDecode model ConnectShare answer
                in
                ( { next | pairAnswerError = "" }, cmd )
            else
                ( { model | pairAnswerError = "" }
                , setRemoteAnswer answer
                )

        CopyShareLink ->
            if model.shareUrl == "" then
                ( model, Cmd.none )
            else
                ( { model | copied = "link", notice = Just (Notice "Link copied" Success) }
                , copyText model.shareUrl
                )

        ShareLink ->
            ( model, shareWithFriend model.shareUrl )

        ShareLinkReady value ->
            case D.decodeValue shareLinkDecoder value of
                Ok ready ->
                    if shareMatches model ready.kind ready.envelope then
                        ( { model | shareUrl = ready.url, shareQr = ready.qr, shareReady = True }, Cmd.none )
                    else
                        ( model, Cmd.none )

                Err _ ->
                    ( model, Cmd.none )

        ShareTextDecoded value ->
            case D.decodeValue shareTextDecoder value of
                Ok decoded ->
                    if decoded.id /= model.shareNonce then
                        ( model, Cmd.none )
                    else if decoded.ok && decoded.envelope /= "" then
                        applyShare model decoded.kind decoded.envelope
                    else
                        ( shareUnreadable model, Cmd.none )

                Err _ ->
                    ( model, Cmd.none )

        TailscaleAddressChanged value ->
            ( { model | tailscaleAddress = value }, setTailscaleAddress value )

        TailscaleAddressLoaded value ->
            case D.decodeValue (D.field "address" D.string) value of
                Ok address ->
                    ( { model | tailscaleAddress = address }, Cmd.none )

                Err _ ->
                    ( model, Cmd.none )

        ConnectionResult value ->
            case
                D.decodeValue
                    (D.map3 (\status detail path -> ( status, detail, path ))
                        (D.field "status" D.string)
                        (D.oneOf [ D.field "detail" D.string, D.succeed "" ])
                        (D.oneOf [ D.field "path" D.string, D.succeed "" ])
                    )
                    value
            of
                Ok ( status, detail, path ) ->
                    let
                        nextStatus =
                            normalizeStatus model.connectionStatus status
                    in
                    ( { model
                        | connectionStatus = nextStatus
                        , iceDetails =
                            if detail == "" then
                                model.iceDetails
                            else
                                detail
                        , viaTailscale =
                            if path == "tailscale" then
                                True

                            else if nextStatus /= "Connected" then
                                False

                            else
                                model.viaTailscale
                      }
                    , Cmd.none
                    )

                Err _ ->
                    ( model, Cmd.none )

        ResetConnection ->
            ( { model
                | pairStep = ChooseRole
                , createdInvitation = ""
                , pastedInvitation = ""
                , createdAnswer = ""
                , pastedAnswer = ""
                , invitationFromLink = False
                , strayAnswer = False
                , readingShare = False
                , shareUrl = ""
                , shareQr = ""
                , shareReady = False
                , shareIntent = NoShareIntent
                , shareNonce = model.shareNonce + 1
                , preparingOffer = False
                , joining = False
                , pairInviteError = ""
                , pairAnswerError = ""
                , connectionStatus = "Disconnected"
                , iceDetails = ""
                , viaTailscale = False
                , notice = Just (Notice "Connection reset" Info)
              }
            , resetConnection ()
            )

        FriendNameChanged value ->
            ( { model | friendName = value, contactError = "" }, Cmd.none )

        RecipientChanged value ->
            ( { model | recipient = value }, Cmd.none )

        SubjectChanged value ->
            ( { model | subject = value }, Cmd.none )

        BodyChanged value ->
            ( { model | body = value }, Cmd.none )

        ChooseRelease choice ->
            ( { model | releaseChoice = choice, openDateError = "" }, Cmd.none )

        CustomDateChanged value ->
            ( { model | releaseChoice = CustomDay value, openDateError = "" }, Cmd.none )

        PrepareEnvelope ->
            let
                found =
                    problems model
            in
            if hasProblems found then
                ( { model | composeTried = True }, Cmd.none )
            else
                ( { model | composeTried = True }, Task.perform SendPrepared Time.now )

        SendPrepared now ->
            if not model.online then
                ( { model | now = now, notice = Just (Notice sealNeedsConnection Info) }, Cmd.none )

            else
                case releaseDelay model.zone now (effectiveChoice model) of
                    Err message ->
                        ( { model | now = now, openDateError = message }, Cmd.none )

                    Ok delay ->
                        ( { model | now = now, openDateError = "", notice = Just (Notice "Sealing your letter…" Info) }
                        , prepareEnvelope
                            (E.object
                                [ ( "recipient", E.string (String.trim model.recipient) )
                                , ( "subject", E.string (String.trim model.subject) )
                                , ( "body", E.string model.body )
                                , ( "releaseHours", E.float delay.hours )
                                , ( "releaseSeconds", E.float delay.seconds )
                                ]
                            )
                        )

        EnvelopeSentResult value ->
            case
                D.decodeValue
                    (D.map2 Tuple.pair
                        (D.field "envelope" D.string)
                        (D.maybe (D.field "confirmed" D.bool))
                    )
                    value
            of
                Ok ( _, confirmed ) ->
                    ( { model
                        | notice =
                            Just
                                (Notice
                                    (if confirmed == Just True then
                                        "Your friend has the letter."
                                     else
                                        "The letter is crossing over."
                                    )
                                    Success
                                )
                      }
                    , Cmd.none
                    )

                Err _ ->
                    ( model, Cmd.none )

        EnvelopeReceivedResult _ ->
            ( { model | notice = Just (Notice "A letter arrived. It will open on its day." Success) }
            , Cmd.none
            )

        OpenSealed raw ->
            if model.online then
                ( { model | openingKey = raw }, decryptEnvelope raw )
            else
                ( { model | notice = Just (Notice openNeedsConnection Info) }, Cmd.none )

        LetterDecryptedResult value ->
            case D.decodeValue letterDecoder value of
                Ok letter ->
                    ( { model
                        | inbox = letter :: model.inbox
                        , openingKey = ""
                        , notice = Just (Notice "The letter is open." Success)
                      }
                    , Cmd.none
                    )

                Err _ ->
                    ( { model | openingKey = "" }, Cmd.none )

        BridgeErrorResult value ->
            case
                D.decodeValue
                    (D.map2 Tuple.pair
                        (D.field "message" D.string)
                        (D.oneOf [ D.field "tone" D.string, D.succeed "error" ])
                    )
                    value
            of
                Ok ( message, tone ) ->
                    ( { model
                        | notice = Just (Notice message (if tone == "info" then Info else Error))
                        , openingKey = ""
                        , preparingOffer = False
                        , joining = False
                      }
                    , Cmd.none
                    )

                Err _ ->
                    ( model, Cmd.none )

        DebugLogResult value ->
            case
                D.decodeValue
                    (D.map2 Tuple.pair
                        (D.field "time" D.string)
                        (D.field "message" D.string)
                    )
                    value
            of
                Ok ( time, message ) ->
                    ( { model | debugLogs = (time ++ "  " ++ message) :: model.debugLogs |> List.take 50 }
                    , Cmd.none
                    )

                Err _ ->
                    ( model, Cmd.none )

        ClearDebugLog ->
            ( { model | debugLogs = [] }, Cmd.none )

        RetryEnvelope envelopeId ->
            if model.online then
                ( model, retryEnvelope envelopeId )
            else
                ( { model | notice = Just (Notice sendNeedsConnection Info) }, Cmd.none )

        SaveDraft ->
            if String.trim model.subject == "" && String.trim model.body == "" && String.trim model.recipient == "" then
                ( { model | notice = Just (Notice "Write a little before saving." Info) }, Cmd.none )
            else
                let
                    choice =
                        effectiveChoice model
                in
                ( { model | notice = Just (Notice "Saved" Success) }
                , saveDraft
                    (E.object
                        [ ( "recipient", E.string model.recipient )
                        , ( "subject", E.string model.subject )
                        , ( "body", E.string model.body )
                        , ( "releaseHours", E.string (choiceHours choice) )
                        , ( "releaseSeconds", E.string (choiceSeconds choice) )
                        , ( "releaseChoice", E.string (choiceKey choice) )
                        ]
                    )
                )

        AddRecipientContact ->
            if String.trim model.friendName == "" then
                ( { model | contactError = "Give your friend a name." }, Cmd.none )
            else if not (looseAddress (String.trim model.recipient)) then
                ( { model | contactError = "That letter address does not look right." }, Cmd.none )
            else
                ( { model
                    | contactError = ""
                    , notice = Just (Notice ("Saved " ++ String.trim model.friendName ++ " to your contacts.") Success)
                  }
                , saveContact
                    (E.object
                        [ ( "name", E.string (String.trim model.friendName) )
                        , ( "address", E.string (String.trim model.recipient) )
                        ]
                    )
                )

        SelectContact address ->
            ( { model
                | recipient = address
                , friendName = namedContact model.contacts address |> Maybe.withDefault model.friendName
              }
            , Cmd.none
            )

        ExportIdentity ->
            ( model, exportIdentity () )

        IdentityExportedResult value ->
            case D.decodeValue (D.field "backup" D.string) value of
                Ok backup ->
                    ( { model | identityBackup = backup, notice = Just (Notice "Your backup is ready" Success) }
                    , Cmd.none
                    )

                Err _ ->
                    ( model, Cmd.none )

        ImportIdentityChanged value ->
            ( { model | importBackup = value }, Cmd.none )

        RequestIdentityRestore ->
            if model.importBackup == "" then
                ( { model | notice = Just (Notice "Paste a backup first." Info) }, Cmd.none )
            else
                ( { model | confirmation = Just "restore-identity" }, Cmd.none )

        RequestOutboxArchive ->
            ( { model | confirmation = Just "archive-outbox" }, Cmd.none )

        RequestSentArchive ->
            ( { model | confirmation = Just "archive-sent" }, Cmd.none )

        CancelConfirmation ->
            ( { model | confirmation = Nothing }, Cmd.none )

        ConfirmAction ->
            case model.confirmation of
                Just "restore-identity" ->
                    ( { model | confirmation = Nothing }, importIdentity model.importBackup )

                Just "archive-outbox" ->
                    ( { model | confirmation = Nothing }, archiveOutbox () )

                Just "archive-sent" ->
                    ( { model | confirmation = Nothing }, archiveSent () )

                _ ->
                    ( { model | confirmation = Nothing }, Cmd.none )

        DownloadIdentity ->
            ( model, downloadIdentity model.identityBackup )

        ImportIdentityFile ->
            ( model, importIdentityFile () )

        IdentityFileLoadedResult value ->
            case D.decodeValue (D.field "backup" D.string) value of
                Ok backup ->
                    ( { model
                        | importBackup = backup
                        , notice = Just (Notice "Backup file loaded. Restore it only if it belongs to this desk." Info)
                      }
                    , Cmd.none
                    )

                Err _ ->
                    ( { model | notice = Just (Notice "That backup file could not be read." Error) }, Cmd.none )

        RestoreOutbox id ->
            ( model, restoreOutbox id )

        DeleteArchivedOutbox id ->
            ( model, deleteArchivedOutbox id )

        RestoreSent id ->
            ( model, restoreSent id )

        DeleteArchivedSent id ->
            ( model, deleteArchivedSent id )

        ConnectivityChanged online ->
            ( { model | online = online }, Cmd.none )

        InstallOffered ->
            ( { model | installOffer = True }, Cmd.none )

        InstallAccepted ->
            ( { model | installOffer = False, installDismissed = True }, Cmd.none )

        AcceptInstall ->
            ( { model | installOffer = False }, acceptInstall () )

        DismissInstall ->
            ( { model | installOffer = False, installDismissed = True }, dismissInstall () )

        StateLoadedResult value ->
            case D.decodeValue stateDecoder value of
                Ok state ->
                    let
                        restored =
                            case List.head state.drafts of
                                Just draft ->
                                    { model
                                        | recipient = draft.recipient
                                        , subject = draft.subject
                                        , body = draft.body
                                        , releaseChoice = coerceChoice model.dev (storedToChoice draft.releaseChoice draft.releaseHours draft.releaseSeconds)
                                    }

                                Nothing ->
                                    model
                    in
                    ( { restored
                        | contacts = state.contacts
                        , drafts = state.drafts
                        , sealed = List.map decodeSealed state.sealed
                        , inbox = state.inbox
                        , outbox = state.outbox
                        , sent = state.sent
                        , archivedOutbox = state.archivedOutbox
                        , archivedSent = state.archivedSent
                      }
                    , Cmd.none
                    )

                Err _ ->
                    ( model, Cmd.none )


view : Model -> Html Msg
view model =
    case model.phase of
        Booting ->
            div [ class "boot" ]
                [ div []
                    [ sprig
                    , p [] [ text "Opening the desk…" ]
                    ]
                ]

        Welcome ->
            welcome model

        Ready ->
            div [ class "app" ]
                [ TopBar.view []
                    [ Brand.view
                        { onPress = Go Desk
                        , mark = sprig
                        , kicker = "Ophelia's"
                        , title = "Rosemaries"
                        }
                    , SectionNav.bar [ attribute "aria-label" "Sections" ]
                        [ sectionTab "Desk" (model.page == Desk) (Go Desk)
                        , sectionTab "Write" (model.page == Compose) (Go Compose)
                        , sectionTab "Inbox" (model.page == Inbox) (Go Inbox)
                        , sectionTab "Pair" (model.page == Pair) (Go Pair)
                        , moreMenu model
                        ]
                    , themeButton model
                    ]
                , noticeView model.notice
                , installHintView model
                , case model.page of
                    Desk ->
                        deskHome model

                    Pair ->
                        pairPage model

                    Compose ->
                        div [ class "screen" ] [ composer model ]

                    Inbox ->
                        div [ class "screen" ] [ inboxPage model ]

                    Outbox ->
                        div [ class "screen" ] [ outboxPage model ]

                    Sent ->
                        div [ class "screen" ] [ sentPage model ]

                    Help ->
                        div [ class "screen" ] [ helpPage ]
                , case model.confirmation of
                    Nothing ->
                        text ""

                    Just action ->
                        confirmationDialog action
                ]


welcome : Model -> Html Msg
welcome model =
    div [ class "app" ]
        [ TopBar.view []
            [ span [ class "brand-copy" ]
                [ span [ class "brand-kicker" ] [ text "Ophelia's" ]
                , span [ class "brand-title" ] [ text "Rosemaries" ]
                ]
            , themeButton model
            ]
        , form [ onSubmit SubmitWelcome ]
            [ FlowersWelcome.viewWith
                [ div [ class "welcome-name" ]
                    [ label [ class "lbl", for "welcome-name" ] [ text "Your name" ]
                    , Field.input
                        ([ id "welcome-name"
                         , type_ "text"
                         , value model.name
                         , placeholder "A name they will know"
                         , attribute "autocomplete" "name"
                         , onInput NameChanged
                         ]
                            ++ described "welcome-name-error" model.nameError
                        )
                    , fieldError "welcome-name-error" model.nameError
                    ]
                ]
                { title = "Welcome"
                , mark = sprig
                , ledes =
                    [ "Ophelia's Rosemaries is a small desk for letters between two friends."
                    , "You write whenever you like, and seal each letter for a day. It stays closed until that day arrives."
                    , "To pass a letter across, you both need to be here together. There is no mailbox in between."
                    , "The desk itself opens again without a connection. Sealing, opening, and sending a letter still need one."
                    ]
                , storyTitle = ""
                , story = []
                , beginLabel =
                    if model.submitting then
                        "Opening…"

                    else
                        "Open my desk"
                , onBegin = SubmitWelcome
                }
            ]
        ]


deskHome : Model -> Html Msg
deskHome model =
    let
        sealedCount =
            List.length model.sealed

        waitingCount =
            List.length (List.filter (\item -> item.status /= "sent") model.outbox)
    in
    div [ class "home" ]
        [ sprig
        , p [ class "today" ] [ text (formatDate model.zone model.now) ]
        , h1 [] [ text (greeting model.zone model.now model.name) ]
        , p [ class "lede" ] [ text "Write whenever you like. Each letter opens on the day you choose." ]
        , if model.online then
            text ""

          else
            offlineNote "You are offline. You can still read and write here."
        , div [ class "counts" ]
            [ p [] [ text (sealedSentence sealedCount) ]
            , if waitingCount == 0 then
                text ""

              else
                p [] [ text (waitingSentence waitingCount) ]
            ]
        , div [ class "actions" ]
            [ if sealedCount > 0 then
                primaryButton [ onClick (Go Inbox) ] "Open your letters"

              else
                primaryButton [ onClick (Go Compose) ] "Write a letter"
            ]
        ]


pairPage : Model -> Html Msg
pairPage model =
    div [ class "screen stack" ]
        [ div []
            [ h1 [] [ text "Pair with a friend" ]
            , if model.pairStep == ChooseRole && model.connectionStatus /= "Connected" then
                div []
                    [ p [ class "lede" ] [ text "When you are both here, a letter can pass between you." ]
                    , p [ class "quiet" ] [ text "A link only helps the two desks find each other. It does not carry the letter." ]
                    ]

              else
                text ""
            , p [ class "quiet" ] [ text "Inviting, joining, and receiving a letter need a connection." ]
            , if model.online then
                text ""

              else
                offlineNote "You are offline. Reaching your friend can wait."
            , p
                [ class "status-line"
                , attribute "data-testid" "connection-status"
                , attribute "data-state" (statusState model.connectionStatus)
                ]
                [ text model.connectionStatus ]
            , if model.viaTailscale then
                p [ class "quiet", attribute "data-testid" "tailscale-path" ]
                    [ text "This connection is using a Tailscale address." ]

              else
                text ""
            ]
        , if model.connectionStatus == "Connected" then
            connectedStep

          else
            pairStep model
        , div [ class "row" ]
            [ ghostButton [ onClick ResetConnection ] "Reset connection"
            ]
        , tailscaleCard model
        , div [ class "card" ]
            [ ghostButton
                [ attribute "aria-expanded" (boolAttr model.showDetails)
                , onClick ToggleDetails
                ]
                "Details"
            , if model.showDetails then
                div []
                    [ p [ class "meta mono" ]
                        [ text
                            (if model.iceDetails == "" then
                                "No connection notes yet."

                             else
                                model.iceDetails
                            )
                        ]
                    , if List.isEmpty model.debugLogs then
                        p [ class "meta" ] [ text "No recent notes." ]

                      else
                        div [ class "log" ] (List.map (\line -> p [ class "mono" ] [ text line ]) model.debugLogs)
                    , ghostButton [ onClick ClearDebugLog ] "Clear"
                    ]

              else
                text ""
            ]
        , identityCard model
        ]


tailscaleCard : Model -> Html Msg
tailscaleCard model =
    let
        problem =
            tailscaleProblem model.tailscaleAddress
    in
    div [ class "card" ]
        [ h2 [] [ text "Tailscale" ]
        , p [ class "quiet" ] [ text "Optional. If you and your friend are on the same Tailscale network, enter the Tailscale IPv4 address of this computer. It is added to the invitation and the answer. Leave this blank and the desks connect as they do now." ]
        , label [ class "lbl", for "tailscale-address" ] [ text "Tailscale address" ]
        , Field.input
            ([ id "tailscale-address"
             , type_ "text"
             , value model.tailscaleAddress
             , placeholder "100.64.x.x"
             , attribute "spellcheck" "false"
             , attribute "autocomplete" "off"
             , attribute "inputmode" "decimal"
             , onInput TailscaleAddressChanged
             ]
                ++ described "tailscale-address-error" problem
            )
        , fieldError "tailscale-address-error" problem
        ]


connectedStep : Html Msg
connectedStep =
    div [ class "card" ]
        [ h2 [] [ text "You are connected" ]
        , p [ class "quiet" ] [ text "A letter can cross whenever you like. This page can stay open while it does." ]
        , div [ class "row" ]
            [ primaryButton [ onClick (Go Compose) ] "Write a letter"
            ]
        ]


pairStep : Model -> Html Msg
pairStep model =
    case model.pairStep of
        ChooseRole ->
            chooseRole

        InvitePrepare ->
            invitePrepare model

        InviteSend ->
            inviteSend model

        InviteAnswer ->
            inviteAnswer model

        JoinPrepare ->
            joinPrepare model

        JoinSend ->
            joinSend model


chooseRole : Html Msg
chooseRole =
    div [ class "pair-paths" ]
        [ Button.view Button.Ghost
            [ class "pair-path", onClick BeginInvite ]
            [ strong [] [ text "Invite a friend" ]
            , span [] [ text "You begin, and a link goes to them." ]
            ]
        , Button.view Button.Ghost
            [ class "pair-path", onClick BeginJoin ]
            [ strong [] [ text "Join a friend" ]
            , span [] [ text "You have an invitation from them." ]
            ]
        ]


invitePrepare : Model -> Html Msg
invitePrepare model =
    div [ class "card" ]
        [ h2 [] [ text "An invitation" ]
        , p [ class "quiet" ] [ text "This prepares a link your friend can open on their desk. It works when you are both here. The link does not deliver a letter." ]
        , if model.preparingOffer then
            p [ class "quiet" ] [ text "Preparing an invitation…" ]

          else
            div [ class "row" ]
                [ primaryButton [ onClick CreateOffer ] "Create an invitation"
                , ghostButton [ onClick BackToRoles ] "Back"
                ]
        ]


inviteSend : Model -> Html Msg
inviteSend model =
    div [ class "card" ]
        [ h2 [] [ text "A link for your friend" ]
        , p [ class "quiet" ] [ text "They can open it on their desk, while this page stays open. If you are near each other, the code can be scanned." ]
        , shareBody model "invitation-link" "Invitation link" "Invitation code" "your-invitation" "Invitation text" "The invitation text can be copied and pasted instead." CopyInvitation "invitation" "Copy invitation text"
        , p [ class "quiet" ] [ text "Their answer comes back to this same page." ]
        , div [ class "row" ]
            [ ghostButton [ onClick ShowAnswerStep ] "Their answer"
            ]
        ]


inviteAnswer : Model -> Html Msg
inviteAnswer model =
    if model.readingShare then
        div [ class "card" ]
            [ h2 [] [ text "An answer" ]
            , p [ class "quiet" ] [ text "Reading their answer…" ]
            ]

    else if model.strayAnswer then
        div [ class "card" ]
            [ h2 [] [ text "An answer arrived" ]
            , p [ class "quiet" ] [ text "This answer belongs on the desk that created the invitation. It can be opened or pasted there. A different desk does not remember that invitation." ]
            , div [ class "row" ]
                [ ghostButton [ onClick BackToRoles ] "Back"
                ]
            ]

    else
        div [ class "card" ]
            [ h2 [] [ text "Their answer" ]
            , p [ class "quiet" ] [ text "A link or an answer can be pasted here. It belongs on this desk, the one that made the invitation." ]
            , if completeAnswer model.pastedAnswer then
                div []
                    [ p [ class "quiet" ] [ text "Their answer is here, whenever you want to connect." ]
                    , div [ class "row" ]
                        [ primaryButton [ onClick SetRemoteAnswer ] "Connect"
                        , ghostButton [ onClick UseDifferentAnswer ] "Paste a different answer"
                        ]
                    ]

              else
                div []
                    [ label [ class "lbl", for "friend-answer" ] [ text "Their link or answer" ]
                    , Field.area
                        ([ class "mono"
                         , id "friend-answer"
                         , rows 3
                         , value model.pastedAnswer
                         , placeholder "Paste a link or answer"
                         , attribute "spellcheck" "false"
                         , onInput PastedAnswerChanged
                         ]
                            ++ described "friend-answer-error" model.pairAnswerError
                        )
                    , fieldError "friend-answer-error" model.pairAnswerError
                    , div [ class "row" ]
                        [ primaryButton [ onClick SetRemoteAnswer ] "Connect"
                        , ghostButton [ onClick BackToInvitation ] "Back"
                        ]
                    ]
            ]


joinPrepare : Model -> Html Msg
joinPrepare model =
    if model.joining then
        div [ class "card" ]
            [ h2 [] [ text "Joining" ]
            , p [ class "quiet" ] [ text "An answer is being prepared." ]
            ]

    else if model.readingShare && model.pastedInvitation == "" then
        div [ class "card" ]
            [ h2 [] [ text "A friend invited you" ]
            , p [ class "quiet" ] [ text "Reading their invitation…" ]
            , div [ class "row" ]
                [ ghostButton [ onClick NotNow ] "Not now"
                ]
            ]

    else if model.invitationFromLink && model.pastedInvitation /= "" then
        div [ class "card" ]
            [ h2 [] [ text "A friend invited you" ]
            , p [ class "quiet" ] [ text "Their invitation is here. You can join whenever you like. It does not send a letter, and it works when you are both on your desks." ]
            , div [ class "row" ]
                [ primaryButton [ onClick AcceptOffer ] "Join them"
                , ghostButton [ onClick NotNow ] "Not now"
                ]
            , div [ class "row" ]
                [ ghostButton [ onClick UseDifferentInvitation ] "Paste a different invitation"
                ]
            ]

    else
        div [ class "card" ]
            [ h2 [] [ text "Join a friend" ]
            , p [ class "quiet" ] [ text "A link or an invitation can be pasted here. Opening it does not send a letter. It works when you are both on your desks." ]
            , label [ class "lbl", for "friend-invitation" ] [ text "Their link or invitation" ]
            , Field.area
                ([ class "mono"
                 , id "friend-invitation"
                 , rows 3
                 , value model.pastedInvitation
                 , placeholder "Paste a link or invitation"
                 , attribute "spellcheck" "false"
                 , onInput PastedInvitationChanged
                 ]
                    ++ described "friend-invitation-error" model.pairInviteError
                )
            , fieldError "friend-invitation-error" model.pairInviteError
            , div [ class "row" ]
                [ primaryButton [ onClick AcceptOffer ] "Create an answer"
                , ghostButton [ onClick BackToRoles ] "Back"
                ]
            ]


joinSend : Model -> Html Msg
joinSend model =
    div [ class "card" ]
        [ h2 [] [ text "An answer for them" ]
        , p [ class "quiet" ] [ text "They can paste this link on the desk that invited you, on that same page. This page can stay open." ]
        , shareBody model "answer-link" "Answer link" "Answer code" "your-answer" "Answer text" "The answer text can be copied and pasted instead." CopyAnswer "answer" "Copy answer text"
        , p [ class "quiet" ] [ text "When the desks meet, this one will notice." ]
        ]


shareBody : Model -> String -> String -> String -> String -> String -> String -> Msg -> String -> String -> Html Msg
shareBody model linkId linkLabel qrAlt textId textLabel hint copyMsg copyKey copyLabel =
    let
        envelope =
            if textId == "your-answer" then
                model.createdAnswer

            else
                model.createdInvitation
    in
    if not model.shareReady then
        p [ class "quiet" ] [ text "Preparing a link…" ]

    else if model.shareUrl == "" then
        div []
            [ p [ class "quiet" ] [ text "A link could not be made. The text is here instead." ]
            , signalText textId textLabel envelope copyMsg copyKey copyLabel model
            ]

    else
        div []
            [ linkField linkId linkLabel model.shareUrl
            , div [ class "row" ]
                [ primaryButton [ onClick CopyShareLink ] "Copy link"
                , if model.canShare && model.shareUrl /= "" then
                    ghostButton [ onClick ShareLink ] "Share link"

                  else
                    text ""
                , copiedMark "link" model
                ]
            , pairQr qrAlt model.shareQr
            , details [ class "fold" ]
                [ summary [] [ text "If a link is awkward" ]
                , p [ class "quiet" ] [ text hint ]
                , signalText textId textLabel envelope copyMsg copyKey copyLabel model
                ]
            ]


linkField : String -> String -> String -> Html msg
linkField fieldId labelText url =
    div []
        [ label [ class "lbl", for fieldId ] [ text labelText ]
        , Field.area
            [ class "mono share-link"
            , id fieldId
            , rows 2
            , readonly True
            , value url
            , placeholder "A link will appear here"
            , attribute "spellcheck" "false"
            ]
        ]


pairQr : String -> String -> Html msg
pairQr labelText qr =
    if qr == "" then
        text ""

    else
        img [ class "pair-qr", src qr, alt labelText ] []


signalText : String -> String -> String -> Msg -> String -> String -> Model -> Html Msg
signalText fieldId labelText envelope copyMsg copyKey copyLabel model =
    div []
        [ label [ class "lbl", for fieldId ] [ text labelText ]
        , Field.area
            [ class "mono"
            , id fieldId
            , rows 3
            , readonly True
            , value envelope
            ]
        , div [ class "row" ]
            [ ghostButton [ onClick copyMsg ] copyLabel
            , copiedMark copyKey model
            ]
        ]


copiedMark : String -> Model -> Html msg
copiedMark key model =
    if model.copied == key then
        span [ class "copied" ] [ text "Copied" ]

    else
        text ""


identityCard : Model -> Html Msg
identityCard model =
    div [ class "card" ]
        [ h2 [] [ text "Your desk" ]
        , label [ class "lbl", for "desk-name" ] [ text "Your name" ]
        , Field.input
            ([ id "desk-name"
             , type_ "text"
             , value model.name
             , onInput NameChanged
             ]
                ++ described "desk-name-error" model.nameError
            )
        , fieldError "desk-name-error" model.nameError
        , div [ class "row" ]
            [ ghostButton [ onClick SaveIdentity ] "Save name"
            ]
        , p [ class "lbl" ] [ text "Your letter address" ]
        , p [ class "mono address" ] [ text (if model.address == "" then "Preparing your address…" else model.address) ]
        , div [ class "row" ]
            [ ghostButton [ onClick CopyAddress ] "Copy address"
            , if model.copied == "address" then
                span [ class "copied" ] [ text "Copied" ]

              else
                text ""
            ]
        , h2 [ class "today" ] [ text "Keep a backup" ]
        , p [ class "quiet" ] [ text "This file holds the keys to your desk. Keep it private." ]
        , div [ class "row" ]
            [ ghostButton [ onClick ExportIdentity ] "Create backup"
            , ghostButton [ onClick CopyBackup ] "Copy backup"
            , ghostButton [ onClick DownloadIdentity ] "Download"
            ]
        , Field.area
            [ class "mono"
            , rows 4
            , readonly True
            , value model.identityBackup
            ]
        , label [ class "lbl", for "restore-json" ] [ text "Backup to restore" ]
        , Field.area
            [ class "mono"
            , id "restore-json"
            , rows 5
            , value model.importBackup
            , placeholder "Paste backup JSON"
            , onInput ImportIdentityChanged
            ]
        , div [ class "row" ]
            [ primaryButton [ onClick RequestIdentityRestore ] "Restore backup"
            , ghostButton [ onClick ImportIdentityFile ] "Import file"
            ]
        ]


composer : Model -> Html Msg
composer model =
    let
        found =
            if model.composeTried then
                problems model

            else
                Problems "" "" ""

        choice =
            effectiveChoice model
    in
    div [ class "card" ]
        [ h1 [] [ text "Write a letter" ]
        , p [ class "lede" ] [ text "Seal it for a day. It opens then, and not before." ]
        , label [ class "lbl", for "friend-name" ] [ text "Their name" ]
        , Field.input
            [ id "friend-name"
            , type_ "text"
            , value model.friendName
            , placeholder "Sam"
            , onInput FriendNameChanged
            ]
        , label [ class "lbl", for "their-address" ] [ text "Their address" ]
        , Field.area
            ([ class "mono"
             , id "their-address"
             , rows 2
             , value model.recipient
             , placeholder "owl1…"
             , attribute "spellcheck" "false"
             , onInput RecipientChanged
             ]
                ++ described "their-address-error" found.recipient
            )
        , fieldError "their-address-error" found.recipient
        , fieldError "contact-error" model.contactError
        , div [ class "row" ]
            [ ghostButton [ onClick AddRecipientContact ] "Save to contacts"
            , ghostButton [ onClick SaveDraft ] "Save draft"
            ]
        , if List.isEmpty model.contacts then
            text ""

          else
            div [ class "chips" ] (List.map contactChip model.contacts)
        , label [ class "lbl", for "subject" ] [ text "Subject" ]
        , Field.input
            ([ id "subject"
             , type_ "text"
             , value model.subject
             , placeholder "A small heading"
             , onInput SubjectChanged
             ]
                ++ described "subject-error" found.subject
            )
        , fieldError "subject-error" found.subject
        , p [ class "lbl" ] [ text "When it opens" ]
        , div [ class "choices", attribute "role" "group", attribute "aria-label" "When it opens" ]
            [ choiceButton "Tomorrow morning" (choice == TomorrowMorning) (ChooseRelease TomorrowMorning)
            , choiceButton "In a few days" (choice == FewDays) (ChooseRelease FewDays)
            , choiceButton "Next week" (choice == NextWeek) (ChooseRelease NextWeek)
            , choiceButton "Choose a date" (isCustom choice) (ChooseRelease (CustomDay (customDate choice)))
            , if model.dev then
                choiceButton "1 second (test)" (choice == TestSecond) (ChooseRelease TestSecond)

              else
                text ""
            ]
        , if isCustom choice then
            div []
                [ label [ class "lbl", for "open-on" ] [ text "Open on" ]
                , Field.input
                    [ id "open-on"
                    , type_ "date"
                    , value (customDate choice)
                    , onInput CustomDateChanged
                    ]
                ]

          else
            text ""
        , fieldError "open-date-error" model.openDateError
        , p [ class "meta" ] [ text (releaseSummary model.zone model.now choice) ]
        , label [ class "lbl", for "letter-body" ] [ text "The letter" ]
        , Field.area
            ([ class "letter-body"
             , id "letter-body"
             , rows 11
             , value model.body
             , placeholder "Write as if they will open this on the day you chose."
             , onInput BodyChanged
             ]
                ++ described "letter-body-error" found.body
            )
        , fieldError "letter-body-error" found.body
        , p [ class "quiet" ] [ text "A draft stays on this desk. Sealing it for its day needs a connection. Sending it needs your friend here too." ]
        , if model.online then
            text ""

          else
            offlineNote "You are offline. You can keep writing."
        , WaxSeal.button [ onClick PrepareEnvelope ] sprigOnWax "Seal & send"
        ]


inboxPage : Model -> Html Msg
inboxPage model =
    div []
        [ h1 [] [ text "Inbox" ]
        , p [ class "lede" ] [ text "Sealed letters wait here until their day." ]
        , p [ class "quiet" ] [ text "Letters already here stay on this desk. Opening a seal needs a connection, to see whether its day has come." ]
        , if model.online then
            text ""

          else
            offlineNote "You are offline. Letters already open stay here."
        , if List.isEmpty model.sealed && List.isEmpty model.inbox then
            p [ class "quiet" ] [ text "No letters yet. When one arrives, it waits here with its seal until the day you chose." ]

          else
            text ""
        , div [ class "stack" ]
            (List.map (sealedCard model) model.sealed)
        , div [ class "stack" ]
            (List.map (openedLetter model.zone) model.inbox)
        ]


sealedCard : Model -> SealedLetter -> Html Msg
sealedCard model letter =
    let
        known =
            namedContact model.contacts letter.from

        sender =
            known |> Maybe.withDefault "A friend"

        opening =
            model.openingKey == letter.raw
    in
    letterSheet opening
        [ p [ class "eyebrow" ] [ text "Sealed" ]
        , h2 [] [ text ("From " ++ sender) ]
        , if known == Nothing && letter.from /= "" then
            p [ class "meta" ] [ text (shortAddress letter.from) ]

          else
            text ""
        , p [ class "meta" ] [ text (opensOn model.zone model.now letter.releaseRound) ]
        , if opening then
            p [ class "lede" ] [ text "The seal gives way." ]

          else
            text ""
        , div [ class "row" ]
            [ primaryButton
                [ disabled opening
                , onClick (OpenSealed letter.raw)
                ]
                (if opening then
                    "Opening…"

                 else
                    "Open"
                )
            ]
        ]


openedLetter : Time.Zone -> Letter -> Html Msg
openedLetter zone letter =
    letterSheet False
        [ h2 [] [ text (if letter.subject == "" then "A letter" else letter.subject) ]
        , p [ class "meta" ] [ text ("From " ++ (if letter.from == "" then "A friend" else letter.from)) ]
        , p [ class "meta" ]
            [ text
                (humanWhen zone
                    (if letter.sentAt /= "" then
                        letter.sentAt

                     else
                        letter.receivedAt
                    )
                )
            ]
        , p [ class "letter-text" ] [ text letter.body ]
        ]


outboxPage : Model -> Html Msg
outboxPage model =
    div []
        [ h1 [] [ text "Outbox" ]
        , p [ class "lede" ] [ text "Letters stay here until they reach your friend." ]
        , p [ class "quiet" ] [ text "Sending one on needs a connection with your friend." ]
        , if List.isEmpty model.outbox then
            p [ class "quiet" ] [ text "Nothing is waiting to go out." ]

          else
            div [ class "stack" ] (List.map (outboxItem model.zone) model.outbox)
        , if List.isEmpty model.outbox then
            text ""

          else
            div [ class "row" ]
                [ ghostButton [ onClick RequestOutboxArchive ] "Archive outbox"
                ]
        , p [ class "meta" ] [ text ("Archived: " ++ String.fromInt (List.length model.archivedOutbox)) ]
        , div [ class "stack" ] (List.map archivedOutbox model.archivedOutbox)
        ]


outboxItem : Time.Zone -> OutboxItem -> Html Msg
outboxItem zone item =
    letterSheet False
        [ div [ class "row" ]
            [ h2 [] [ text item.subject ]
            , span [ class "pill" ] [ text (deliveryLabel item.status) ]
            ]
        , p [ class "meta" ]
            [ text
                ("To "
                    ++ (if item.recipientName /= "" then
                            item.recipientName

                        else
                            shortAddress item.recipient
                       )
                )
            ]
        , p [ class "meta" ] [ text (humanWhen zone item.createdAt) ]
        , if item.error == "" then
            text ""

          else
            p [ class "field-error" ] [ text item.error ]
        , if item.status == "failed" || item.status == "pending" then
            ghostButton [ onClick (RetryEnvelope item.id) ] "Retry"

          else
            text ""
        ]


archivedOutbox : OutboxItem -> Html Msg
archivedOutbox item =
    div [ class "card" ]
        [ p [] [ text item.subject ]
        , div [ class "row" ]
            [ ghostButton [ onClick (RestoreOutbox item.id) ] "Restore"
            , ghostButton [ onClick (DeleteArchivedOutbox item.id) ] "Delete"
            ]
        ]


sentPage : Model -> Html Msg
sentPage model =
    div []
        [ h1 [] [ text "Letters you sent" ]
        , p [ class "lede" ] [ text "A copy stays on this desk, whether or not it has arrived." ]
        , if List.isEmpty model.sent then
            p [ class "quiet" ] [ text "When you seal a letter, the full text remains here." ]

          else
            div [ class "stack" ] (List.map (sentLetter model.zone) model.sent)
        , if List.isEmpty model.sent then
            text ""

          else
            div [ class "row" ]
                [ ghostButton [ onClick RequestSentArchive ] "Archive sent letters"
                ]
        , p [ class "meta" ] [ text ("Archived: " ++ String.fromInt (List.length model.archivedSent)) ]
        , div [ class "stack" ] (List.map archivedSent model.archivedSent)
        ]


sentLetter : Time.Zone -> SentLetter -> Html Msg
sentLetter zone letter =
    letterSheet False
        [ div [ class "row" ]
            [ h2 [] [ text letter.subject ]
            , span [ class "pill" ] [ text (deliveryLabel letter.status) ]
            ]
        , p [ class "meta" ] [ text ("To " ++ shortAddress letter.to) ]
        , p [ class "meta" ]
            [ text
                (humanWhen zone
                    (if letter.sentAtLocal /= "" then
                        letter.sentAtLocal

                     else
                        letter.sentAt
                    )
                )
            ]
        , p [ class "letter-text" ] [ text letter.body ]
        ]


archivedSent : SentLetter -> Html Msg
archivedSent letter =
    div [ class "card" ]
        [ p [] [ text letter.subject ]
        , div [ class "row" ]
            [ ghostButton [ onClick (RestoreSent letter.id) ] "Restore"
            , ghostButton [ onClick (DeleteArchivedSent letter.id) ] "Delete"
            ]
        ]


helpPage : Html Msg
helpPage =
    div [ class "card" ]
        [ h1 [] [ text "How letters open" ]
        , p [ class "lede" ] [ text "A letter stays sealed until the day you chose. Both of you need to be here to pass it across. Nothing waits on a server in between." ]
        , div [ class "stack" ]
            [ faq "How do I invite a friend?"
                "One of you creates an invitation and sends the link. The other opens it and sends an answer link back. That link is pasted on the inviting desk, then Connect. The text can still be pasted if a link is awkward. This works when you are both here. The link does not carry the letter."
            , faq "What if a firewall is in the way?"
                "On Pair, each of you can enter the Tailscale IPv4 address of your own computer. The desks then try that path as well. On this computer the address is what tailscale ip -4 prints. Leave the field empty and nothing about the connection changes."
            , faq "When can a letter be read?"
                "Not before the day it was sealed for. The seal is a public time lock, so neither of you can open it early."
            , faq "Do we both need to be here?"
                "Yes. The letter passes directly between your two browsers. If it cannot cross yet, it waits in your outbox."
            , faq "What still needs a connection?"
                "Sealing or opening a letter asks a public time lock whether the day has come. Passing a letter to a friend does too. The desk, a draft, and letters already stored here do not."
            , faq "Where do the letters live?"
                "On this device, in this browser. A backup file holds your desk's keys. Keep that file private."
            , faq "Does changing my name change my address?"
                "No. Your name is what a friend sees. The address stays with this browser until you restore a backup."
            ]
        , div [ class "row" ]
            [ ghostButton [ onClick (Go Desk) ] "Return to desk"
            ]
        ]


faq : String -> String -> Html Msg
faq question answer =
    details [ class "fold" ]
        [ summary [] [ text question ]
        , p [ class "quiet" ] [ text answer ]
        ]


confirmationDialog : String -> Html Msg
confirmationDialog action =
    div [ class "dialog-backdrop", attribute "role" "presentation" ]
        [ div
            [ class "dialog-card"
            , attribute "role" "dialog"
            , attribute "aria-modal" "true"
            , attribute "aria-labelledby" "confirm-title"
            ]
            [ h2 [ id "confirm-title" ]
                [ text
                    (case action of
                        "restore-identity" ->
                            "Restore this desk?"

                        "archive-outbox" ->
                            "Archive the outbox?"

                        "archive-sent" ->
                            "Archive sent letters?"

                        _ ->
                            "Continue?"
                    )
                ]
            , p [ class "lede" ]
                [ text
                    (case action of
                        "restore-identity" ->
                            "This replaces the keys on this desk. Keep a backup somewhere safe."

                        "archive-outbox" ->
                            "These letters move into the archive on this device."

                        "archive-sent" ->
                            "These copies move into the archive on this device."

                        _ ->
                            "Continue with this?"
                    )
                ]
            , div [ class "row" ]
                [ ghostButton [ onClick CancelConfirmation ] "Cancel"
                , primaryButton [ onClick ConfirmAction ] "Confirm"
                ]
            ]
        ]


sectionTab : String -> Bool -> Msg -> Html Msg
sectionTab label current msg =
    SectionNav.tab
        { label = label
        , short = Just label
        , current = current
        , attrs =
            onClick msg
                :: (if current then
                        [ attribute "aria-current" "page" ]

                    else
                        []
                   )
        }


moreMenu : Model -> Html Msg
moreMenu model =
    let
        current =
            model.page == Outbox || model.page == Sent || model.page == Help
    in
    SectionNav.more
        { open = model.moreOpen
        , current = current
        , toggleId = "more-toggle"
        , panelId = "more-panel"
        , onToggle = ToggleMore
        , items =
            [ sectionTab ("Outbox (" ++ String.fromInt (List.length model.outbox) ++ ")") (model.page == Outbox) (Go Outbox)
            , sectionTab ("Sent (" ++ String.fromInt (List.length model.sent) ++ ")") (model.page == Sent) (Go Sent)
            , sectionTab "Help" (model.page == Help) (Go Help)
            ]
        }


themeButton : Model -> Html Msg
themeButton model =
    Button.theme { dark = model.theme == "dark", onPress = ToggleTheme }


installHintView : Model -> Html Msg
installHintView model =
    if not model.installOffer || model.installDismissed then
        text ""

    else
        InstallHint.view
            { message = "Rosemaries can sit on your home screen. Only if you want it. You can still add it later from the browser menu."
            , onAdd = AcceptInstall
            , onDismiss = DismissInstall
            }


offlineNote : String -> Html msg
offlineNote message =
    p [ class "quiet offline-note", attribute "data-testid" "offline-note" ] [ text message ]


noticeView : Maybe Notice -> Html Msg
noticeView maybeNotice =
    div [ class "notice-slot", attribute "aria-live" "polite" ]
        [ case maybeNotice of
            Nothing ->
                text ""

            Just note ->
                div
                    [ class ("notice notice-" ++ toneName note.tone)
                    , attribute "role"
                        (if note.tone == Error then
                            "alert"

                         else
                            "status"
                        )
                    ]
                    [ p [] [ text note.text ]
                    , plainButton [ onClick DismissNotice ] "Dismiss"
                    ]
        ]


choiceButton : String -> Bool -> Msg -> Html Msg
choiceButton label pressed msg =
    Choice.view { label = label, pressed = pressed, onPress = msg }


contactChip : Contact -> Html Msg
contactChip contact =
    Button.view Button.Ghost
        [ class "chip", onClick (SelectContact contact.address) ]
        [ text contact.name ]


tailscaleProblem : String -> String
tailscaleProblem raw =
    let
        value =
            String.trim raw
    in
    if value == "" || isTailscaleAddress value then
        ""

    else if List.length (String.split "." value) >= 4 then
        "Use the Tailscale IPv4 address from this computer, such as 100.64.x.x."

    else
        ""


isTailscaleAddress : String -> Bool
isTailscaleAddress value =
    case ipv4Octets (String.trim value) of
        Just (a :: b :: _) ->
            a == 100 && b >= 64 && b <= 127

        _ ->
            False


ipv4Octets : String -> Maybe (List Int)
ipv4Octets value =
    case String.split "." value of
        [ first, second, third, fourth ] ->
            List.foldr collectOctet (Just []) [ first, second, third, fourth ]

        _ ->
            Nothing


collectOctet : String -> Maybe (List Int) -> Maybe (List Int)
collectOctet part acc =
    case ( parseOctet part, acc ) of
        ( Just n, Just rest ) ->
            Just (n :: rest)

        _ ->
            Nothing


parseOctet : String -> Maybe Int
parseOctet part =
    if part == "" || (String.length part > 1 && String.startsWith "0" part) then
        Nothing

    else
        case String.toInt part of
            Just n ->
                if n >= 0 && n <= 255 then
                    Just n

                else
                    Nothing

            Nothing ->
                Nothing


fieldError : String -> String -> Html msg
fieldError errorId message =
    if message == "" then
        text ""

    else
        p [ class "field-error", id errorId, attribute "role" "alert" ] [ text message ]


described : String -> String -> List (Html.Attribute msg)
described errorId message =
    if message == "" then
        []

    else
        [ attribute "aria-describedby" errorId
        , attribute "aria-invalid" "true"
        ]


boolAttr : Bool -> String
boolAttr flag =
    if flag then
        "true"

    else
        "false"


sprig : Html msg
sprig =
    span [ class "sprig", attribute "aria-hidden" "true" ] []


sprigOnWax : Html msg
sprigOnWax =
    span [ class "sprig-on-wax", attribute "aria-hidden" "true" ] []


primaryButton : List (Html.Attribute Msg) -> String -> Html Msg
primaryButton attrs label =
    Button.view Button.Primary attrs [ text label ]


ghostButton : List (Html.Attribute Msg) -> String -> Html Msg
ghostButton attrs label =
    Button.view Button.Ghost attrs [ text label ]


plainButton : List (Html.Attribute Msg) -> String -> Html Msg
plainButton attrs label =
    Button.view Button.Plain attrs [ text label ]


letterSheet : Bool -> List (Html Msg) -> Html Msg
letterSheet opening children =
    LetterCard.view
        [ class
            ("card"
                ++ (if opening then
                        " is-opening"

                    else
                        ""
                   )
            )
        ]
        children

sealNeedsConnection : String
sealNeedsConnection =
    "Sealing needs a connection, so the letter can wait for its day. Your draft is still here."


openNeedsConnection : String
openNeedsConnection =
    "Opening the seal needs a connection. The letter stays here, still sealed."


friendNeedsConnection : String
friendNeedsConnection =
    "Reaching your friend needs a connection. You can still write on this desk."


sendNeedsConnection : String
sendNeedsConnection =
    "Sending needs a connection with your friend. The letter is still here."


toneName : NoticeTone -> String
toneName tone =
    case tone of
        Success ->
            "success"

        Error ->
            "error"

        Info ->
            "info"


problems : Model -> Problems
problems model =
    let
        address =
            String.trim model.recipient
    in
    { recipient =
        if address == "" then
            "Add your friend's letter address."
        else if not (looseAddress address) then
            "That letter address does not look right."
        else
            ""
    , subject =
        if String.trim model.subject == "" then
            "Give the letter a subject."
        else
            ""
    , body =
        if String.trim model.body == "" then
            "Write a few lines before sealing."
        else
            ""
    }


hasProblems : Problems -> Bool
hasProblems found =
    found.recipient /= "" || found.subject /= "" || found.body /= ""


looseAddress : String -> Bool
looseAddress address =
    String.startsWith "owl1" address && String.length address > 20


effectiveChoice : Model -> ReleaseChoice
effectiveChoice model =
    case model.releaseChoice of
        TestSecond ->
            if model.dev then
                TestSecond
            else
                TomorrowMorning

        other ->
            other


choiceKey : ReleaseChoice -> String
choiceKey choice =
    case choice of
        TomorrowMorning ->
            "tomorrow"

        FewDays ->
            "few-days"

        NextWeek ->
            "next-week"

        CustomDay date ->
            "date:" ++ date

        TestSecond ->
            "test-second"


choiceHours : ReleaseChoice -> String
choiceHours choice =
    case choice of
        FewDays ->
            "72"

        NextWeek ->
            "168"

        TestSecond ->
            "0"

        _ ->
            "24"


choiceSeconds : ReleaseChoice -> String
choiceSeconds choice =
    case choice of
        TestSecond ->
            "1"

        _ ->
            "0"


storedToChoice : String -> String -> String -> ReleaseChoice
storedToChoice choice hours seconds =
    if choice == "test-second" || seconds == "1" then
        TestSecond
    else if choice == "few-days" || (choice == "" && hours == "72") then
        FewDays
    else if choice == "next-week" || (choice == "" && hours == "168") then
        NextWeek
    else if String.startsWith "date:" choice then
        CustomDay (String.dropLeft 5 choice)
    else
        TomorrowMorning


coerceChoice : Bool -> ReleaseChoice -> ReleaseChoice
coerceChoice dev choice =
    case choice of
        TestSecond ->
            if dev then
                TestSecond
            else
                TomorrowMorning

        other ->
            other


isCustom : ReleaseChoice -> Bool
isCustom choice =
    case choice of
        CustomDay _ ->
            True

        _ ->
            False


customDate : ReleaseChoice -> String
customDate choice =
    case choice of
        CustomDay date ->
            date

        _ ->
            ""


releaseDelay : Time.Zone -> Time.Posix -> ReleaseChoice -> Result String Delay
releaseDelay zone now choice =
    case choice of
        TestSecond ->
            Ok { hours = 0, seconds = 1 }

        _ ->
            Result.map
                (\millis ->
                    { hours = toFloat (millis - Time.posixToMillis now) / 3600000
                    , seconds = 0
                    }
                )
                (releaseMillis zone now choice)


releaseSummary : Time.Zone -> Time.Posix -> ReleaseChoice -> String
releaseSummary zone now choice =
    case choice of
        TestSecond ->
            "Opens a second after you seal it."

        FewDays ->
            "Opens about three days from now."

        NextWeek ->
            "Opens about a week from now."

        _ ->
            case releaseMillis zone now choice of
                Ok millis ->
                    "Opens " ++ formatWhen zone (Time.millisToPosix millis) ++ "."

                Err message ->
                    message


releaseMillis : Time.Zone -> Time.Posix -> ReleaseChoice -> Result String Int
releaseMillis zone now choice =
    let
        nowMs =
            Time.posixToMillis now
    in
    case choice of
        TomorrowMorning ->
            Ok (morningAfter zone now)

        FewDays ->
            Ok (nowMs + 72 * 3600000)

        NextWeek ->
            Ok (nowMs + 168 * 3600000)

        TestSecond ->
            Ok (nowMs + 1000)

        CustomDay date ->
            morningOn zone now date


morningAfter : Time.Zone -> Time.Posix -> Int
morningAfter zone now =
    let
        ( year, month, day ) =
            civilFromDays (civilDay zone now + 1)
    in
    localWallMillis zone year month day 8 0 0


morningOn : Time.Zone -> Time.Posix -> String -> Result String Int
morningOn zone now raw =
    case parseDate raw of
        Nothing ->
            Err "Choose a date."

        Just ( year, month, day ) ->
            if daysFromCivil year month day <= civilDay zone now then
                Err "Choose a later day."
            else
                Ok (localWallMillis zone year month day 8 0 0)


{-| UTC millis of a civil wall-clock time, using the offset in effect then. -}
localWallMillis : Time.Zone -> Int -> Int -> Int -> Int -> Int -> Int -> Int
localWallMillis zone year month day hour minute second =
    let
        naive =
            daysFromCivil year month day * 86400000
                + hour * 3600000
                + minute * 60000
                + second * 1000

        resolved guess =
            let
                utc =
                    naive - guess * 60000

                actual =
                    zoneOffsetMinutes zone (Time.millisToPosix utc)
            in
            if actual == guess then
                utc
            else
                let
                    utcNext =
                        naive - actual * 60000

                    actualNext =
                        zoneOffsetMinutes zone (Time.millisToPosix utcNext)
                in
                if actualNext == actual then
                    utcNext
                else
                    naive - actualNext * 60000
    in
    resolved (zoneOffsetMinutes zone (Time.millisToPosix naive))


zoneOffsetMinutes : Time.Zone -> Time.Posix -> Int
zoneOffsetMinutes zone time =
    civilDay zone time * 1440 + Time.toHour zone time * 60 + Time.toMinute zone time - floorMinutes time


floorMinutes : Time.Posix -> Int
floorMinutes time =
    floor (toFloat (Time.posixToMillis time) / 60000)


normalizeStatus : String -> String -> String
normalizeStatus previous raw =
    case raw of
        "disconnected" ->
            "Disconnected"

        "closed" ->
            "Disconnected"

        "new" ->
            if previous == "" then
                "Disconnected"
            else
                previous

        "connected" ->
            "Connected"

        "connecting" ->
            "Connecting…"

        "failed" ->
            "Could not connect"

        "waiting-for-answer" ->
            "Waiting for your friend…"

        "waiting-for-peer" ->
            "Waiting for your friend…"

        _ ->
            raw


statusState : String -> String
statusState status =
    case status of
        "Connected" ->
            "connected"

        "Waiting for your friend…" ->
            "waiting"

        "Connecting…" ->
            "waiting"

        "Could not connect" ->
            "error"

        _ ->
            "idle"


deliveryLabel : String -> String
deliveryLabel status =
    case status of
        "failed" ->
            "Not delivered"

        "pending" ->
            "Waiting to send"

        "sent" ->
            "Delivered"

        other ->
            other


greeting : Time.Zone -> Time.Posix -> String -> String
greeting zone now name =
    let
        hour =
            Time.toHour zone now

        hello =
            if hour < 12 then
                "Good morning"
            else if hour < 17 then
                "Good afternoon"
            else if hour < 21 then
                "Good evening"
            else
                "Good night"
    in
    hello ++ ", " ++ name


sealedSentence : Int -> String
sealedSentence count =
    case count of
        0 ->
            "Nothing is sealed right now."

        1 ->
            "1 letter is sealed."

        _ ->
            String.fromInt count ++ " letters are sealed."


waitingSentence : Int -> String
waitingSentence count =
    case count of
        1 ->
            "1 letter is waiting to go out."

        _ ->
            String.fromInt count ++ " letters are waiting to go out."


namedContact : List Contact -> String -> Maybe String
namedContact contacts address =
    contacts
        |> List.filter (\contact -> contact.address == address)
        |> List.head
        |> Maybe.map .name


shortAddress : String -> String
shortAddress address =
    if address == "" then
        "A friend"
    else if String.length address <= 18 then
        address
    else
        String.left 8 address ++ "…" ++ String.right 4 address


opensOn : Time.Zone -> Time.Posix -> Int -> String
opensOn zone now round =
    if round < 1 then
        "Opens on its day"
    else
        let
            opensMs =
                1692803367 * 1000 + (round - 1) * 3000

            opens =
                Time.millisToPosix opensMs

            diff =
                civilDay zone opens - civilDay zone now
        in
        if opensMs <= Time.posixToMillis now then
            "Ready to open"
        else if diff <= 0 then
            "Opens today"
        else if diff == 1 then
            "Opens tomorrow"
        else if diff < 7 then
            "Opens " ++ weekdayName (Time.toWeekday zone opens)
        else
            "Opens " ++ formatDate zone opens


humanWhen : Time.Zone -> String -> String
humanWhen zone raw =
    case parseIso raw of
        Just time ->
            formatWhen zone time

        Nothing ->
            if raw == "" then
                "Undated"
            else
                raw


formatDate : Time.Zone -> Time.Posix -> String
formatDate zone time =
    weekdayName (Time.toWeekday zone time)
        ++ " "
        ++ String.fromInt (Time.toDay zone time)
        ++ " "
        ++ monthName (Time.toMonth zone time)
        ++ " "
        ++ String.fromInt (Time.toYear zone time)


formatWhen : Time.Zone -> Time.Posix -> String
formatWhen zone time =
    formatDate zone time
        ++ " at "
        ++ String.padLeft 2 '0' (String.fromInt (Time.toHour zone time))
        ++ ":"
        ++ String.padLeft 2 '0' (String.fromInt (Time.toMinute zone time))


parseIso : String -> Maybe Time.Posix
parseIso raw =
    let
        trimmed =
            String.left 19 raw
    in
    case String.split "T" trimmed of
        [ date, time ] ->
            case ( parseDate date, String.split ":" time ) of
                ( Just ( year, month, day ), [ hours, minutes, seconds ] ) ->
                    Maybe.map3
                        (\hour minute second ->
                            Time.millisToPosix
                                (daysFromCivil year month day * 86400000 + hour * 3600000 + minute * 60000 + second * 1000)
                        )
                        (String.toInt hours)
                        (String.toInt minutes)
                        (String.toInt (String.left 2 seconds))

                _ ->
                    Nothing

        _ ->
            Nothing


parseDate : String -> Maybe ( Int, Int, Int )
parseDate value =
    case String.split "-" value of
        [ years, months, days ] ->
            Maybe.map3 (\year month day -> ( year, month, day ))
                (String.toInt years)
                (String.toInt months)
                (String.toInt days)

        _ ->
            Nothing


civilDay : Time.Zone -> Time.Posix -> Int
civilDay zone time =
    daysFromCivil (Time.toYear zone time) (monthNumber (Time.toMonth zone time)) (Time.toDay zone time)


daysFromCivil : Int -> Int -> Int -> Int
daysFromCivil year month day =
    let
        y =
            if month <= 2 then
                year - 1
            else
                year

        era =
            if y >= 0 then
                y // 400
            else
                (y - 399) // 400

        yoe =
            y - era * 400

        monthAdj =
            if month > 2 then
                month - 3
            else
                month + 9

        dayOfYear =
            (153 * monthAdj + 2) // 5 + day - 1

        dayOfEra =
            yoe * 365 + (yoe // 4) - (yoe // 100) + dayOfYear
    in
    era * 146097 + dayOfEra - 719468


civilFromDays : Int -> ( Int, Int, Int )
civilFromDays days =
    let
        z =
            days + 719468

        era =
            if z >= 0 then
                z // 146097
            else
                (z - 146096) // 146097

        doe =
            z - era * 146097

        yoe =
            (doe - (doe // 1460) + (doe // 36524) - (doe // 146096)) // 365

        y =
            yoe + era * 400

        doy =
            doe - (365 * yoe + (yoe // 4) - (yoe // 100))

        mp =
            (5 * doy + 2) // 153

        day =
            doy - ((153 * mp + 2) // 5) + 1

        month =
            if mp < 10 then
                mp + 3
            else
                mp - 9

        year =
            if month <= 2 then
                y + 1
            else
                y
    in
    ( year, month, day )


monthNumber : Time.Month -> Int
monthNumber month =
    case month of
        Time.Jan ->
            1

        Time.Feb ->
            2

        Time.Mar ->
            3

        Time.Apr ->
            4

        Time.May ->
            5

        Time.Jun ->
            6

        Time.Jul ->
            7

        Time.Aug ->
            8

        Time.Sep ->
            9

        Time.Oct ->
            10

        Time.Nov ->
            11

        Time.Dec ->
            12


monthName : Time.Month -> String
monthName month =
    case month of
        Time.Jan ->
            "January"

        Time.Feb ->
            "February"

        Time.Mar ->
            "March"

        Time.Apr ->
            "April"

        Time.May ->
            "May"

        Time.Jun ->
            "June"

        Time.Jul ->
            "July"

        Time.Aug ->
            "August"

        Time.Sep ->
            "September"

        Time.Oct ->
            "October"

        Time.Nov ->
            "November"

        Time.Dec ->
            "December"


weekdayName : Time.Weekday -> String
weekdayName day =
    case day of
        Time.Mon ->
            "Monday"

        Time.Tue ->
            "Tuesday"

        Time.Wed ->
            "Wednesday"

        Time.Thu ->
            "Thursday"

        Time.Fri ->
            "Friday"

        Time.Sat ->
            "Saturday"

        Time.Sun ->
            "Sunday"


hashFor : Page -> String
hashFor page =
    case page of
        Desk ->
            "#desk"

        Compose ->
            "#write"

        Inbox ->
            "#inbox"

        Pair ->
            "#pair"

        Outbox ->
            "#outbox"

        Sent ->
            "#sent"

        Help ->
            "#help"


initialPairStep : String -> PairStep
initialPairStep location =
    if String.contains "#i." location || String.contains "%23i." location then
        JoinPrepare
    else if String.contains "#a." location || String.contains "%23a." location then
        InviteAnswer
    else
        ChooseRole


isShareText : String -> Bool
isShareText value =
    String.contains "#i." value
        || String.contains "#a." value
        || String.contains "%23i." value
        || String.contains "%23a." value


{-| A pasted answer is ready when it is a whole signaling object, not a fragment. -}
completeAnswer : String -> Bool
completeAnswer raw =
    case D.decodeString answerObjectDecoder (String.trim raw) of
        Ok _ ->
            True

        Err _ ->
            False


answerObjectDecoder : D.Decoder ()
answerObjectDecoder =
    D.map3 (\_ _ _ -> ())
        (D.field "type" answerTypeDecoder)
        (D.field "sdp" sessionDecoder)
        (D.field "expiresAt" D.float)


answerTypeDecoder : D.Decoder ()
answerTypeDecoder =
    D.andThen
        (\value ->
            if value == "answer" then
                D.succeed ()
            else
                D.fail "not an answer"
        )
        D.string


sessionDecoder : D.Decoder ()
sessionDecoder =
    D.map2 (\_ _ -> ())
        (D.field "type" D.string)
        (D.field "sdp" D.string)


decodeRequest : Int -> String -> E.Value
decodeRequest id text =
    E.object
        [ ( "id", E.int id )
        , ( "text", E.string text )
        ]


askDecode : Model -> ShareIntent -> String -> ( Model, Cmd Msg )
askDecode model intent text =
    let
        id =
            model.shareNonce + 1
    in
    ( { model | shareNonce = id, shareIntent = intent }
    , decodeShareText (decodeRequest id text)
    )


shareRequest : String -> String -> E.Value
shareRequest kind envelope =
    E.object
        [ ( "kind", E.string kind )
        , ( "envelope", E.string envelope )
        ]


type alias ShareTextPayload =
    { id : Int
    , ok : Bool
    , kind : String
    , envelope : String
    }


shareTextDecoder : D.Decoder ShareTextPayload
shareTextDecoder =
    D.map4 ShareTextPayload
        (D.field "id" D.int)
        (D.field "ok" D.bool)
        (D.field "kind" D.string)
        (D.field "envelope" D.string)


type alias ShareLinkPayload =
    { kind : String
    , url : String
    , qr : String
    , envelope : String
    }


shareLinkDecoder : D.Decoder ShareLinkPayload
shareLinkDecoder =
    D.map4 ShareLinkPayload
        (D.field "kind" D.string)
        (D.field "url" D.string)
        (D.field "qr" D.string)
        (D.field "envelope" D.string)


shareMatches : Model -> String -> String -> Bool
shareMatches model kind envelope =
    envelope
        /= ""
        && ((kind == "invitation" && envelope == model.createdInvitation)
                || (kind == "answer" && envelope == model.createdAnswer)
           )


applyShare : Model -> String -> String -> ( Model, Cmd Msg )
applyShare model kind envelope =
    case model.shareIntent of
        AcceptShare ->
            if kind == "invitation" then
                ( { model
                    | pastedInvitation = envelope
                    , invitationFromLink = False
                    , pairInviteError = ""
                    , shareIntent = NoShareIntent
                    , pairStep = JoinPrepare
                    , joining = True
                  }
                , acceptOffer envelope
                )
            else
                ( { model
                    | pairInviteError = "This link is an answer, and this step is for an invitation."
                    , shareIntent = NoShareIntent
                    , joining = False
                  }
                , Cmd.none
                )

        ConnectShare ->
            if kind == "answer" && model.createdInvitation /= "" then
                ( { model
                    | pastedAnswer = envelope
                    , pairAnswerError = ""
                    , shareIntent = NoShareIntent
                    , pairStep = InviteAnswer
                  }
                , setRemoteAnswer envelope
                )
            else if kind /= "answer" then
                ( { model
                    | pairAnswerError = "This link is an invitation, and this step is for an answer."
                    , shareIntent = NoShareIntent
                  }
                , Cmd.none
                )
            else
                ( { model
                    | strayAnswer = True
                    , pairStep = InviteAnswer
                    , page = Pair
                    , pastedAnswer = ""
                    , shareIntent = NoShareIntent
                    , readingShare = False
                  }
                , Cmd.none
                )

        PrefillShare ->
            ( prefillShare model kind envelope, Cmd.none )

        NoShareIntent ->
            ( model, Cmd.none )


prefillShare : Model -> String -> String -> Model
prefillShare model kind envelope =
    if kind == "invitation" then
        { model
            | pastedInvitation = envelope
            , invitationFromLink = True
            , pairStep = JoinPrepare
            , page = Pair
            , pairInviteError = ""
            , strayAnswer = False
            , readingShare = False
            , shareIntent = NoShareIntent
        }
    else if model.createdInvitation /= "" then
        { model
            | pastedAnswer = envelope
            , pairStep = InviteAnswer
            , page = Pair
            , strayAnswer = False
            , pairAnswerError = ""
            , readingShare = False
            , shareIntent = NoShareIntent
        }
    else
        { model
            | pairStep = InviteAnswer
            , page = Pair
            , strayAnswer = True
            , pastedAnswer = ""
            , readingShare = False
            , shareIntent = NoShareIntent
        }


shareUnreadable : Model -> Model
shareUnreadable model =
    case model.shareIntent of
        AcceptShare ->
            { model
                | pairInviteError = "This link could not be read. The text can be pasted instead."
                , shareIntent = NoShareIntent
                , readingShare = False
                , joining = False
            }

        ConnectShare ->
            { model
                | pairAnswerError = "This link could not be read. The text can be pasted instead."
                , shareIntent = NoShareIntent
                , readingShare = False
            }

        _ ->
            { model
                | pairStep = ChooseRole
                , page = Pair
                , readingShare = False
                , shareIntent = NoShareIntent
                , joining = False
                , notice = Just (Notice "This link could not be read." Info)
            }


pageFromHash : String -> Page
pageFromHash location =
    if String.contains "#help" location then
        Help
    else if String.contains "#outbox" location then
        Outbox
    else if String.contains "#sent" location then
        Sent
    else if String.contains "#compose" location || String.contains "#write" location then
        Compose
    else if String.contains "#inbox" location then
        Inbox
    else if isShareText location || String.contains "#owl" location || String.contains "#pair" location then
        Pair
    else
        Desk


letterDecoder : D.Decoder Letter
letterDecoder =
    D.map7 Letter
        (D.field "id" D.string)
        (D.field "from" D.string)
        (D.field "subject" D.string)
        (D.field "body" D.string)
        (D.field "releaseRound" D.int)
        (D.field "sentAt" D.string)
        (D.oneOf [ D.field "receivedAt" D.string, D.succeed "" ])


decodeSealed : String -> SealedLetter
decodeSealed raw =
    case
        D.decodeString
            (D.map3 (\fromAddress round received -> SealedLetter raw fromAddress round received)
                (D.oneOf [ D.field "from" D.string, D.succeed "" ])
                (D.oneOf [ D.field "releaseRound" D.int, D.succeed 0 ])
                (D.oneOf [ D.field "receivedAt" D.string, D.succeed "" ])
            )
            raw
    of
        Ok letter ->
            letter

        Err _ ->
            SealedLetter raw "" 0 ""


stateDecoder : D.Decoder LoadedState
stateDecoder =
    D.map8 LoadedState
        (D.field "contacts" (D.list contactDecoder))
        (D.field "drafts" (D.list draftDecoder))
        (D.field "sealed" (D.list D.string))
        (D.field "opened" (D.list letterDecoder))
        (D.field "outbox" (D.list outboxDecoder))
        (D.field "sent" (D.list sentDecoder))
        (D.field "archivedOutbox" (D.list outboxDecoder))
        (D.field "archivedSent" (D.list sentDecoder))


type alias LoadedState =
    { contacts : List Contact
    , drafts : List Draft
    , sealed : List String
    , inbox : List Letter
    , outbox : List OutboxItem
    , sent : List SentLetter
    , archivedOutbox : List OutboxItem
    , archivedSent : List SentLetter
    }


contactDecoder : D.Decoder Contact
contactDecoder =
    D.map2 Contact
        (D.field "name" D.string)
        (D.field "address" D.string)


draftDecoder : D.Decoder Draft
draftDecoder =
    D.map6 Draft
        (D.field "recipient" D.string)
        (D.field "subject" D.string)
        (D.field "body" D.string)
        (D.field "releaseHours" D.string)
        (D.field "releaseSeconds" D.string)
        (D.oneOf [ D.field "releaseChoice" D.string, D.succeed "" ])


outboxDecoder : D.Decoder OutboxItem
outboxDecoder =
    D.map8 OutboxItem
        (D.field "id" D.string)
        (D.field "subject" D.string)
        (D.oneOf [ D.field "recipient" D.string, D.succeed "" ])
        (D.oneOf [ D.field "recipientName" D.string, D.succeed "" ])
        (D.field "status" D.string)
        (D.field "envelope" D.string)
        (D.field "createdAt" D.string)
        (D.field "error" D.string)


sentDecoder : D.Decoder SentLetter
sentDecoder =
    D.map8 SentLetter
        (D.field "id" D.string)
        (D.field "to" D.string)
        (D.field "subject" D.string)
        (D.field "body" D.string)
        (D.field "releaseRound" D.int)
        (D.field "sentAt" D.string)
        (D.field "status" D.string)
        (D.oneOf [ D.field "sentAtLocal" D.string, D.succeed "" ])
