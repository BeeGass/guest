//! A place for your code on another machine, for as long as it needs it.
//!
//! This version answers three questions before anybody is let in, and changes nothing anywhere:
//! which addresses code in a guest can reach ([`reach`]), what would travel to the other machine
//! ([`pack`]), and whether that machine can have guests ([`ask`], with the numbers from [`room`]).
//!
//! The rules come from the models and proofs in the repository. Where a number or a list is proven
//! there, a test compares it with the one here.

pub mod ask;
pub mod json;
pub mod pack;
pub mod reach;
pub mod room;
