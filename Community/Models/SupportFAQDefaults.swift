// Generated from the HelpDesk support question bank. Edit live copies in the admin portal (Support → Quick answers).

import Foundation

enum SupportFAQDefaults {
    static let topics: [String] = ["Getting started", "Posts", "Help Deck", "Messages", "Account & safety"]

    static let items: [SupportFAQ] = [
        SupportFAQ(id: "faq01", topic: "Getting started", question: "What is HelpDesk?", answer: "HelpDesk is a community app for asking for help and offering help to people near you and in groups you care about, like housing, jobs or buy & sell.", order: 1),
        SupportFAQ(id: "faq02", topic: "Getting started", question: "What's the difference between an Ask and an Offer post?", answer: "An Ask post is when you need something, like a room, a ride or a recommendation. An Offer post is when you have something to give, like an item, a service, a deal or an event. Ask posts have an amber tag, Offer posts a pink one.", order: 2),
        SupportFAQ(id: "faq03", topic: "Getting started", question: "How do I make a post?", answer: "Tap + in the bottom bar. Choose Ask or Offer, write your post, add up to 6 photos if you like, and optionally link a group. Then tap Post.", order: 3),
        SupportFAQ(id: "faq04", topic: "Getting started", question: "What are Circles?", answer: "Circles are groups. Topics are interests like Housing, Jobs & Gigs or Buy & Sell. Places are states, cities and countries. Join a circle to see its posts and post into it.", order: 4),
        SupportFAQ(id: "faq05", topic: "Getting started", question: "What is \"Near you\"?", answer: "In Circles > Places, Near you shows the circle for where you are, based on your location. If you don't see it, tap Allow to turn on location.", order: 5),
        SupportFAQ(id: "faq06", topic: "Getting started", question: "Is HelpDesk free?", answer: "Yes. Creating an account, posting and messaging are free.", order: 6),
        SupportFAQ(id: "faq07", topic: "Posts", question: "How do I contact the person who posted?", answer: "On an Ask post, tap the Message icon (the speech bubble) to open a chat with them straight away. You'll find the chat in the Messages tab.", order: 7),
        SupportFAQ(id: "faq08", topic: "Posts", question: "What does Boost do?", answer: "Boost (the up arrow) moves an Ask post higher so more people see it. Tap it again to remove your boost. Boost is only on Ask posts.", order: 8),
        SupportFAQ(id: "faq09", topic: "Posts", question: "How do I share a post?", answer: "Tap the Share arrow on the post, then choose WhatsApp, Instagram, Copy link or another app. People with HelpDesk open the post directly; others are asked to download the app.", order: 9),
        SupportFAQ(id: "faq10", topic: "Posts", question: "How do I see comments or reply?", answer: "Tap anywhere on a post to open its Help card, then type in the comment box at the bottom.", order: 10),
        SupportFAQ(id: "faq11", topic: "Posts", question: "How do I save a post?", answer: "Open the post and tap the bookmark. Find saved posts in Circles by tapping the bookmark at the top.", order: 11),
        SupportFAQ(id: "faq12", topic: "Posts", question: "How do I delete my post or change its group?", answer: "Tap ••• on your post. Choose Delete Post, or Link group to change which group it appears in.", order: 12),
        SupportFAQ(id: "faq13", topic: "Help Deck", question: "What is the Help Deck?", answer: "The Help Deck shows help cards from people near you, one at a time. Swipe right to offer help, or left to skip.", order: 13),
        SupportFAQ(id: "faq14", topic: "Help Deck", question: "What happens when I swipe right?", answer: "The person gets your offer to help. Once they accept, you can chat in the Messages tab.", order: 14),
        SupportFAQ(id: "faq15", topic: "Help Deck", question: "How do I make a help card?", answer: "On the Help Deck, tap +. Choose Ask or Offer, write what you need or offer, pick a few tags and add photos if you like.", order: 15),
        SupportFAQ(id: "faq16", topic: "Help Deck", question: "How do I see cards from further away?", answer: "Tap the filter icon at the top of the Help Deck and drag the slider (1 to 100 miles). Remote cards always show.", order: 16),
        SupportFAQ(id: "faq17", topic: "Help Deck", question: "Why is my Help Deck empty?", answer: "There may be no cards within your distance yet. Widen the distance filter, check that location is on, or tap + to post one yourself.", order: 17),
        SupportFAQ(id: "faq18", topic: "Messages", question: "Where are my chats?", answer: "In the Messages tab. Inbox has your chats and offers you've received; Waiting has offers you sent that haven't been accepted yet.", order: 18),
        SupportFAQ(id: "faq19", topic: "Messages", question: "Someone offered to help. How do I reply?", answer: "Open Messages, find their offer in Inbox and tap Accept to start chatting, or Decline.", order: 19),
        SupportFAQ(id: "faq20", topic: "Messages", question: "What do the notifications show?", answer: "The bell on Home shows likes, comments, offers and messages. Tap one to go to that post or chat.", order: 20),
        SupportFAQ(id: "faq21", topic: "Messages", question: "I'm not getting notifications.", answer: "Check your phone's Settings > Notifications > HelpDesk and make sure they're allowed. Then open HelpDesk again.", order: 21),
        SupportFAQ(id: "faq22", topic: "Messages", question: "How do I report a message?", answer: "Press and hold the message in the chat, then choose Report.", order: 22),
        SupportFAQ(id: "faq23", topic: "Account & safety", question: "How do I report a post or block someone?", answer: "Tap ••• on their post and choose Report or Block. Blocked people's posts no longer show for you. Our team reviews every report.", order: 23),
        SupportFAQ(id: "faq24", topic: "Account & safety", question: "How do I change my name or profile photo?", answer: "Go to your Profile and tap Edit profile.", order: 24),
        SupportFAQ(id: "faq25", topic: "Account & safety", question: "Is my location shared with others?", answer: "No. Your location is only used on your phone to show nearby help cards and your Near you circle. Your exact location is never shown on posts.", order: 25),
        SupportFAQ(id: "faq26", topic: "Account & safety", question: "How do I turn location on or off?", answer: "Open your phone's Settings, find HelpDesk, then Location.", order: 26),
        SupportFAQ(id: "faq27", topic: "Account & safety", question: "How do I delete my account?", answer: "Go to Profile > Settings > Delete account. A pop-up explains what happens, then you confirm. Your account is hidden right away, and all your data (posts, comments and chats) is permanently deleted after 30 days. Sign back in within those 30 days to cancel.", order: 27),
        SupportFAQ(id: "faq28", topic: "Account & safety", question: "Something else is wrong.", answer: "Tap Talk to a person and a support person will get back to you shortly, right here in the chat.", order: 28),
    ]
}
